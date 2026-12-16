//go:build ignore
// +build ignore

// Run with go run stage.go DIST NEW_MODULE. No module downloads are required.
package main

import (
	"encoding/json"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"regexp"
	"runtime"
)

func stage(sdk, dest string) error {
	var spec struct {
		Version   string
		Platforms map[string]struct {
			SHA string `json:"binary_sha256"`
		}
	}
	raw, err := os.ReadFile(filepath.Join(sdk, "tarsc.lock"))
	if err != nil {
		return err
	}
	if err = json.Unmarshal(raw, &spec); err != nil {
		return err
	}
	if !regexp.MustCompile(`^[0-9]+\.[0-9]+\.[0-9]+(-[a-zA-Z0-9.-]+)?$`).MatchString(spec.Version) || len(spec.Platforms) == 0 {
		return fmt.Errorf("invalid SDK lock")
	}
	if _, err = os.Lstat(dest); !os.IsNotExist(err) {
		return fmt.Errorf("expected a new module path: %s", dest)
	}
	tmp, err := os.MkdirTemp(filepath.Dir(dest), ".tars2go-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(tmp)
	write := func(name string, data []byte) error { return os.WriteFile(filepath.Join(tmp, name), data, 0644) }
	if err = write("go.mod", []byte("module github.com/TarsCloud/TarsGo/tars/tools/tars2go\n\ngo 1.16\n")); err != nil {
		return err
	}
	_, source, _, _ := runtime.Caller(0)
	if err = os.Mkdir(filepath.Join(tmp, "scripts"), 0755); err != nil {
		return err
	}
	if err = write("tarsc.lock", raw); err != nil {
		return err
	}
	for _, name := range []string{"main.go", "launch.go", "scripts/install-tarsc.sh", "scripts/install-tarsc.ps1"} {
		data, err := os.ReadFile(filepath.Join(filepath.Dir(source), "..", name))
		if err != nil {
			return err
		}
		if err = write(name, data); err != nil {
			return err
		}
	}
	return os.Rename(tmp, dest)
}

func main() {
	if len(os.Args) != 3 {
		log.Fatal("usage: go run stage.go DIST NEW_MODULE")
	}
	if err := stage(os.Args[1], os.Args[2]); err != nil {
		log.Fatal(err)
	}
}
