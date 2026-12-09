package config

import (
	"bytes"
	"os"
	"path/filepath"
)

// WriteNiriConfig replaces path only once niri accepts content. The temp file sits beside the target so relative includes resolve.
func WriteNiriConfig(path string, content []byte) error {
	_, err := writeNiriConfig(path, content, false)
	return err
}

// WriteNiriConfigIfChanged skips writing and renaming when target already has identical bytes,
// avoiding unnecessary niri config reloads on startup.
func WriteNiriConfigIfChanged(path string, content []byte) (bool, error) {
	return writeNiriConfig(path, content, true)
}

func writeNiriConfig(path string, content []byte, skipUnchanged bool) (bool, error) {
	target := niriWriteTarget(path)
	unchanged := false
	if existing, err := os.ReadFile(target); err == nil && bytes.Equal(existing, content) {
		unchanged = true
		if skipUnchanged {
			return false, nil
		}
	}

	dir := filepath.Dir(target)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return false, err
	}
	tmp, err := os.CreateTemp(dir, filepath.Base(target)+".*.tmp")
	if err != nil {
		return false, err
	}
	defer os.Remove(tmp.Name())

	_, err = tmp.Write(content)
	if cerr := tmp.Close(); err == nil {
		err = cerr
	}
	if err != nil {
		return false, err
	}
	if err := os.Chmod(tmp.Name(), 0o644); err != nil {
		return false, err
	}
	// Bytes already on disk need no second verdict. When skipUnchanged is false, the rename still runs:
	// niri reloads on it and the shell's frame layout sync waits for that reload.
	if !unchanged {
		if out, err := NiriValidateFile(tmp.Name()); err != nil {
			return false, niriValidateError(out, err)
		}
	}
	if err := os.Rename(tmp.Name(), target); err != nil {
		return false, err
	}
	return !unchanged, nil
}

// dms/outputs.kdl links to the active profile, and the write has to land on the profile.
func niriWriteTarget(path string) string {
	if resolved, err := filepath.EvalSymlinks(path); err == nil {
		return resolved
	}
	link, err := os.Readlink(path)
	if err != nil {
		return path
	}
	if filepath.IsAbs(link) {
		return link
	}
	return filepath.Join(filepath.Dir(path), link)
}
