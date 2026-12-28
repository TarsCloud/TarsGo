// tars2go carries the release lock and bootstrap scripts only.
package main

import (
	"crypto/sha256"
	"embed"
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
)

//go:embed tarsc.lock scripts/install-tarsc.sh scripts/install-tarsc.ps1
var bootstrap embed.FS

func install(args []string, ensure bool) error {
	if len(args) != 0 && (len(args) != 2 || args[0] != "--assets") {
		return fmt.Errorf("usage: tars2go --install-tarsc [--assets DIRECTORY]")
	}
	dir, err := os.MkdirTemp("", "tars2go-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)
	if err = os.Mkdir(filepath.Join(dir, "scripts"), 0700); err != nil {
		return err
	}
	script := "scripts/install-tarsc.sh"
	if runtime.GOOS == "windows" {
		script = "scripts/install-tarsc.ps1"
	}
	for _, name := range []string{"tarsc.lock", script} {
		data, err := bootstrap.ReadFile(name)
		if err != nil {
			return err
		}
		if err = os.WriteFile(filepath.Join(dir, name), data, 0600); err != nil {
			return err
		}
	}
	path := filepath.Join(dir, script)
	if ensure {
		args = []string{"--ensure"}
	}
	cmd := exec.Command("sh", append([]string{path}, args...)...)
	if runtime.GOOS == "windows" {
		if ensure {
			args[0] = "-Ensure"
		} else if len(args) > 0 {
			args[0] = "-Assets"
		}
		cmd = exec.Command("powershell.exe", append([]string{"-NoProfile", "-NonInteractive", "-File", path}, args...)...)
	}
	// The embedded script is temporary. Show the persistent launcher in recovery instructions.
	cmd.Env = append(os.Environ(), "TARSC_GO_LAUNCHER=1")
	cmd.Stderr = os.Stderr
	if !ensure {
		cmd.Stdout = os.Stdout
	}
	return cmd.Run()
}

func compiler() (string, error) {
	override, err := external()
	if err != nil {
		return "", err
	}
	data, err := bootstrap.ReadFile("tarsc.lock")
	if err != nil {
		return "", err
	}
	var spec struct {
		Version   string
		Platforms map[string]struct {
			SHA string `json:"binary_sha256"`
		}
	}
	if err := json.Unmarshal(data, &spec); err != nil {
		return "", err
	}
	host := runtime.GOOS + "-" + runtime.GOARCH
	if host == "linux-arm" {
		host = "linux-armv7"
	}
	expected := spec.Platforms[host].SHA
	if len(expected) != 64 {
		return "", fmt.Errorf("no locked tarsc for %s", host)
	}
	valid := func(path string) bool {
		info, err := os.Stat(path)
		if err != nil || !info.Mode().IsRegular() || (runtime.GOOS != "windows" && info.Mode()&0111 == 0) {
			return false
		}
		b, err := os.ReadFile(path)
		return err == nil && fmt.Sprintf("%x", sha256.Sum256(b)) == expected
	}
	if override != "" {
		if !valid(override) {
			return "", fmt.Errorf("tarsc SHA256 mismatch or not executable: %s", override)
		}
		return override, nil
	}
	exe := "tarsc"
	if runtime.GOOS == "windows" {
		exe += ".exe"
	}
	if path, err := exec.LookPath(exe); err == nil && filepath.IsAbs(path) && valid(path) {
		return path, nil
	}
	base := os.Getenv("TARSC_CACHE_DIR")
	if base == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			return "", err
		}
		base = filepath.Join(home, ".tars", "versions")
	}
	path, err := filepath.Abs(filepath.Join(base, spec.Version, host, expected, exe))
	if err != nil {
		return "", err
	}
	if valid(path) {
		return path, nil
	}
	if os.Getenv("TARSC_AUTO_INSTALL") != "0" {
		if err := install(nil, true); err != nil {
			return "", fmt.Errorf("install tarsc: %w", err)
		}
	}
	if !valid(path) {
		return "", fmt.Errorf("missing tarsc %s (%s). Run: %q --install-tarsc", spec.Version, host, os.Args[0])
	}
	return path, nil
}

func main() {
	var err error
	if len(os.Args) > 1 && os.Args[1] == "--install-tarsc" {
		err = install(os.Args[2:], false)
	} else {
		var tool string
		tool, err = compiler()
		if err == nil {
			runCompiler(tool)
		}
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
