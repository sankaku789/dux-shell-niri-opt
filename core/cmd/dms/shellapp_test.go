package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

func TestMergedSettingsAppliesConfigD(t *testing.T) {
	dir := t.TempDir()
	write := func(name, body string) {
		path := filepath.Join(dir, name)
		if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(path, []byte(body), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	write("settings.json", `{"screenshotCursor":false,"screenshotFormat":"png","screenshotQuality":80}`)
	write("config.d/10-a.json", `{"screenshotCursor":true,"screenshotFormat":"jpg"}`)
	write("config.d/20-b.json", `{"screenshotFormat":"ppm"}`)
	write("config.d/30-bad.json", `{`)
	write("config.d/.backup.json", `{"screenshotQuality":10}`)

	var got map[string]any
	if err := json.Unmarshal(mergedSettings(dir), &got); err != nil {
		t.Fatal(err)
	}
	want := map[string]any{"screenshotCursor": true, "screenshotFormat": "ppm", "screenshotQuality": float64(80)}
	for key, value := range want {
		if got[key] != value {
			t.Errorf("%s = %v, want %v", key, got[key], value)
		}
	}
}

func TestPersistentShellBaseDirAndHotReloadEnv(t *testing.T) {
	cacheRoot := t.TempDir()
	t.Setenv("XDG_CACHE_HOME", cacheRoot)
	t.Setenv("DMS_DISABLE_HOT_RELOAD", "")

	baseDir := persistentShellBaseDir("/run/user/1000/dms-shell")
	wantBase := filepath.Join(cacheRoot, "dms", "shell")
	if baseDir != wantBase {
		t.Fatalf("persistentShellBaseDir = %q, want %q", baseDir, wantBase)
	}

	managedPath := filepath.Join(wantBase, "abcdef0123456789")
	if !isManagedShellDir(managedPath) {
		t.Fatalf("isManagedShellDir(%q) = false, want true", managedPath)
	}
	if isManagedShellDir(filepath.Join(cacheRoot, "custom-shell")) {
		t.Fatalf("isManagedShellDir(custom) = true, want false")
	}

	hasDisableHotReload := func(env []string) bool {
		for _, entry := range env {
			if entry == "DMS_DISABLE_HOT_RELOAD=1" {
				return true
			}
		}
		return false
	}

	if !hasDisableHotReload(dmsExtraEnv(managedPath)) {
		t.Fatalf("expected DMS_DISABLE_HOT_RELOAD=1 for managed path %q", managedPath)
	}
	if hasDisableHotReload(dmsExtraEnv(filepath.Join(cacheRoot, "custom-shell"))) {
		t.Fatalf("unexpected DMS_DISABLE_HOT_RELOAD=1 for custom path")
	}

	t.Setenv("DMS_DISABLE_HOT_RELOAD", "0")
	if hasDisableHotReload(dmsExtraEnv(managedPath)) {
		t.Fatalf("unexpected DMS_DISABLE_HOT_RELOAD=1 when user already set DMS_DISABLE_HOT_RELOAD")
	}
}
