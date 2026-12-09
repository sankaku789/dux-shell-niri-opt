package main

import (
	"context"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"

	"github.com/duxlabs-dev/dux-go/shellapp"
	"github.com/duxlabs-dev/dux-shell/core/internal/clipolicy"
	"github.com/duxlabs-dev/dux-shell/core/internal/gpu"
	"github.com/duxlabs-dev/dux-shell/core/internal/log"
	"github.com/duxlabs-dev/dux-shell/core/internal/qtbaseembed"
	"github.com/duxlabs-dev/dux-shell/core/internal/server"
	"github.com/duxlabs-dev/dux-shell/core/internal/shellembed"
	"github.com/duxlabs-dev/dux-shell/core/internal/utils"
	"github.com/spf13/afero"
)

var shellApp = shellapp.New(shellapp.Config{
	ID:                     "dms",
	LegacyIDs:              []string{"danklinux"},
	EnvPrefix:              "DMS",
	QSAppID:                "dev.duxlabs.shell",
	Version:                Version,
	Embedded:               embeddedShell{},
	QtBase:                 qtbaseembed.Extract,
	Boot:                   bootBackend,
	PreLaunch:              preLaunch,
	ExtraEnv:               dmsExtraEnv,
	OnUIExit:               logStartupFailure,
	SessionRestartExitCode: dmsSessionRestartExitCode,
	TryManagedRestart:      trySystemdRestart,
})

type embeddedShell struct{}

func (embeddedShell) Available() bool { return shellembed.Available() }

func persistentShellBaseDir(fallback string) string {
	cacheDir, err := os.UserCacheDir()
	if err != nil || cacheDir == "" {
		return fallback
	}
	return filepath.Join(cacheDir, "dms", "shell")
}

func isManagedShellDir(configPath string) bool {
	baseDir := persistentShellBaseDir("")
	if baseDir == "" || configPath == "" {
		return false
	}
	rel, err := filepath.Rel(baseDir, configPath)
	if err != nil {
		return false
	}
	return rel != ".." && !strings.HasPrefix(rel, ".."+string(filepath.Separator))
}

func (embeddedShell) Extract(baseDir string) (string, error) {
	return shellembed.Extract(persistentShellBaseDir(baseDir))
}

func (embeddedShell) Prune(baseDir, keep string) {
	shellembed.Prune(persistentShellBaseDir(baseDir), keep)
}

type dmsBackend struct {
	srv    *server.Server
	done   chan error
	cancel context.CancelFunc
}

func (b *dmsBackend) SocketPath() string { return b.srv.SocketPath() }

func (b *dmsBackend) Close() {
	b.cancel()
	b.srv.Close()
}

func (b *dmsBackend) Done() <-chan error { return b.done }

func bootBackend(ctx context.Context) (shellapp.Backend, error) {
	server.CLIVersion = Version

	srv := server.New()
	if err := srv.Listen(); err != nil {
		return nil, err
	}

	ctx, cancel := context.WithCancel(ctx)
	backend := &dmsBackend{srv: srv, done: make(chan error, 1), cancel: cancel}
	go srv.WaitReady(ctx)
	go func() {
		defer cancel()
		defer func() {
			if r := recover(); r != nil {
				backend.done <- fmt.Errorf("server panic: %v", r)
			}
		}()
		backend.done <- srv.Serve(false)
	}()

	return backend, nil
}

func preLaunch() {
	go printASCII()
	ensureFontCache()
}

type launchSettings struct {
	WallpaperFillMode    string `json:"wallpaperFillMode"`
	QmlCacheEnabled      bool   `json:"qmlCacheEnabled"`
	RenderControlEnabled bool   `json:"renderControlEnabled"`
}

func settingsFiles(dir string) []string {
	extra, _ := filepath.Glob(filepath.Join(dir, "config.d", "*.json"))
	files := make([]string, 0, 1+len(extra))
	files = append(files, filepath.Join(dir, "settings.json"))
	for _, path := range extra {
		// FolderListModel skips hidden files, so .backup.json is not a settings file.
		if strings.HasPrefix(filepath.Base(path), ".") {
			continue
		}
		files = append(files, path)
	}
	return files
}

// Same order as SettingsData: settings.json, then config.d/*.json by name, later files win.
func mergedSettings(dir string) []byte {
	merged := map[string]json.RawMessage{}
	for _, path := range settingsFiles(dir) {
		data, err := os.ReadFile(path)
		if err != nil {
			continue
		}
		var keys map[string]json.RawMessage
		if json.Unmarshal(data, &keys) != nil {
			continue
		}
		for key, value := range keys {
			merged[key] = value
		}
	}
	if len(merged) == 0 {
		return nil
	}
	data, _ := json.Marshal(merged)
	return data
}

func shellSettings() []byte {
	configDir, err := os.UserConfigDir()
	if err != nil {
		return nil
	}
	return mergedSettings(filepath.Join(configDir, "dms"))
}

func loadLaunchSettings() launchSettings {
	cfg := launchSettings{
		QmlCacheEnabled:      true,
		RenderControlEnabled: true,
	}
	configDir, err := os.UserConfigDir()
	if err != nil {
		return cfg
	}
	for _, path := range settingsFiles(filepath.Join(configDir, "dms")) {
		data, err := os.ReadFile(path)
		if err != nil {
			continue
		}
		_ = json.Unmarshal(data, &cfg)
	}
	return cfg
}

// shell.qml turns these on with pragmas, which only the runtime's environment can override.
func runtimeSwitchEnv(cfg launchSettings) []string {
	var env []string
	if !cfg.QmlCacheEnabled {
		env = append(env, "QS_DISABLE_DISK_CACHE=1")
	}
	if !cfg.RenderControlEnabled {
		env = append(env, "QS_DISABLE_RENDER_CONTROL=1")
	}
	return env
}

// Qt < 6.10 reserves a JS stack slot per object of the shell's whole type tree while
// creating it, which overflows the 4 MiB default and breaks early handlers (#4175).
const qmlJSStackSize = 16 << 20

func dmsExtraEnv(configPath string) []string {
	var env []string
	if os.Getenv("DMS_DISABLE_HOT_RELOAD") == "" && isManagedShellDir(configPath) {
		env = append(env, "DMS_DISABLE_HOT_RELOAD=1")
	}
	if selfPath, err := os.Executable(); err == nil {
		env = append(env, "DMS_EXECUTABLE="+selfPath)
	}
	cfg := loadLaunchSettings()
	if os.Getenv("QSG_USE_SIMPLE_ANIMATION_DRIVER") == "" && cfg.WallpaperFillMode == "Scrolling" {
		env = append(env, "QSG_USE_SIMPLE_ANIMATION_DRIVER=1")
	}
	env = append(env, runtimeSwitchEnv(cfg)...)
	if _, set := os.LookupEnv("MALLOC_CONF"); !set {
		env = append(env, "MALLOC_CONF=thp:never,narenas:4,dirty_decay_ms:3000")
	}
	if os.Getenv("QV4_JS_MAX_STACK_SIZE") == "" {
		env = append(env, "QV4_JS_MAX_STACK_SIZE="+strconv.Itoa(qmlJSStackSize))
	}
	env = append(env, gpu.ShellEnv()...)
	policyEnv, err := clipolicy.ShellEnv(afero.NewOsFs())
	if err != nil {
		log.Errorf("CLI policy unreadable, enforcing every shell switch and ignoring its lock settings: %v", err)
	}
	env = append(env, policyEnv...)
	// systemd user services miss the login shell PATH, so tools in ~/.local/bin
	// (herdr, pip/cargo installs) would be invisible to the shell and its children.
	for _, entry := range utils.EnvWithUserBinPath(nil) {
		if strings.HasPrefix(entry, "PATH=") {
			env = append(env, entry)
		}
	}
	return env
}
