package main

import (
	"os"
	"path/filepath"
	"testing"
	"time"
)

func TestEnsureFontCacheForSkipsFcListOnWarmBoot(t *testing.T) {
	dir := t.TempDir()
	fcCacheDir := filepath.Join(dir, "fontconfig")
	if err := os.MkdirAll(fcCacheDir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(fcCacheDir, "cache-1"), []byte("ok"), 0o644); err != nil {
		t.Fatal(err)
	}
	stampPath := filepath.Join(dir, "dms", "font-cache-check.json")

	fcListCalls := 0
	rebuildCalls := 0
	runFcList := func() ([]byte, error) {
		fcListCalls++
		return []byte("Inter\tRegular\t\nJetBrains Mono\tRegular\t\n"), nil
	}
	rebuild := func() { rebuildCalls++ }

	fonts := []string{"JetBrains Mono", "Inter"}
	ensureFontCacheFor(fonts, stampPath, []string{fcCacheDir}, runFcList, rebuild)
	if fcListCalls != 1 || rebuildCalls != 0 {
		t.Fatalf("cold boot: fcListCalls=%d rebuildCalls=%d, want 1, 0", fcListCalls, rebuildCalls)
	}

	// Second boot with unchanged fontconfig cache and fonts must skip fc-list.
	ensureFontCacheFor([]string{"Inter", "JetBrains Mono"}, stampPath, []string{fcCacheDir}, runFcList, rebuild)
	if fcListCalls != 1 || rebuildCalls != 0 {
		t.Fatalf("warm boot: fcListCalls=%d rebuildCalls=%d, want 1, 0", fcListCalls, rebuildCalls)
	}

	// Changing configured fonts invalidates the stamp.
	ensureFontCacheFor([]string{"Inter", "Noto Sans"}, stampPath, []string{fcCacheDir}, runFcList, rebuild)
	if fcListCalls != 2 || rebuildCalls != 1 {
		t.Fatalf("missing font: fcListCalls=%d rebuildCalls=%d, want 2, 1", fcListCalls, rebuildCalls)
	}

	// Modifying the fontconfig cache directory invalidates the stamp.
	nextTime := time.Now().Add(2 * time.Second)
	if err := os.WriteFile(filepath.Join(fcCacheDir, "cache-2"), []byte("ok"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.Chtimes(fcCacheDir, nextTime, nextTime); err != nil {
		t.Fatal(err)
	}
	ensureFontCacheFor(fonts, stampPath, []string{fcCacheDir}, runFcList, rebuild)
	if fcListCalls != 3 || rebuildCalls != 1 {
		t.Fatalf("changed cache dir: fcListCalls=%d rebuildCalls=%d, want 3, 1", fcListCalls, rebuildCalls)
	}

	// Empty fontconfig cache dir must never be trusted from a prior stamp.
	if err := os.Remove(filepath.Join(fcCacheDir, "cache-1")); err != nil {
		t.Fatal(err)
	}
	if err := os.Remove(filepath.Join(fcCacheDir, "cache-2")); err != nil {
		t.Fatal(err)
	}
	ensureFontCacheFor(fonts, stampPath, []string{fcCacheDir}, func() ([]byte, error) {
		fcListCalls++
		return nil, nil
	}, rebuild)
	if fcListCalls != 4 || rebuildCalls != 2 {
		t.Fatalf("empty cache dir: fcListCalls=%d rebuildCalls=%d, want 4, 2", fcListCalls, rebuildCalls)
	}
}
