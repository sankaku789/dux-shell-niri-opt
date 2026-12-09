package config

import (
	"os"
	"path/filepath"
	"testing"
	"time"
)

func TestWriteNiriConfigIfChangedSkipsIdenticalFile(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "layout.kdl")
	content := []byte("layout {\n}\n")

	if err := os.WriteFile(path, content, 0o644); err != nil {
		t.Fatalf("seed file: %v", err)
	}
	oldTime := time.Now().Add(-10 * time.Minute).Truncate(time.Second)
	if err := os.Chtimes(path, oldTime, oldTime); err != nil {
		t.Fatalf("chtimes: %v", err)
	}

	changed, err := WriteNiriConfigIfChanged(path, content)
	if err != nil {
		t.Fatalf("WriteNiriConfigIfChanged: %v", err)
	}
	if changed {
		t.Fatalf("expected changed=false for identical content")
	}

	info, err := os.Stat(path)
	if err != nil {
		t.Fatalf("stat: %v", err)
	}
	if !info.ModTime().Equal(oldTime) {
		t.Fatalf("expected file mtime to remain %v, got %v", oldTime, info.ModTime())
	}
}

func TestWriteNiriConfigAlwaysRenamesIdenticalFile(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "layout.kdl")
	content := []byte("layout {\n}\n")

	if err := os.WriteFile(path, content, 0o644); err != nil {
		t.Fatalf("seed file: %v", err)
	}
	oldTime := time.Now().Add(-10 * time.Minute).Truncate(time.Second)
	if err := os.Chtimes(path, oldTime, oldTime); err != nil {
		t.Fatalf("chtimes: %v", err)
	}

	if err := WriteNiriConfig(path, content); err != nil {
		t.Fatalf("WriteNiriConfig: %v", err)
	}

	info, err := os.Stat(path)
	if err != nil {
		t.Fatalf("stat: %v", err)
	}
	if info.ModTime().Equal(oldTime) {
		t.Fatalf("expected WriteNiriConfig to replace file so niri reloads")
	}
}
