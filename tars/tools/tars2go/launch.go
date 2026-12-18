package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
)

// Use only explicit overrides. A PATH lookup could select this launcher again.
func external() (string, error) {
	var selected string
	self, err := os.Executable()
	if err != nil {
		return "", err
	}
	me, err := os.Stat(self)
	if err != nil {
		return "", err
	}
	for _, key := range []string{"TARSC_EXECUTABLE", "TARSC_BIN"} {
		p := os.Getenv(key)
		if p == "" {
			continue
		}
		info, err := os.Stat(p)
		if !filepath.IsAbs(p) || err != nil || !info.Mode().IsRegular() {
			return "", fmt.Errorf("%s requires an absolute tarsc executable: %s", key, p)
		}
		if os.SameFile(me, info) {
			return "", fmt.Errorf("%s points to this tars2go launcher", key)
		}
		if selected != "" {
			first, err := os.Stat(selected)
			if err != nil || !os.SameFile(first, info) {
				return "", fmt.Errorf("conflicting TARSC_EXECUTABLE and TARSC_BIN")
			}
		}
		selected = p
	}
	return selected, nil
}

func runCompiler(tool string) {
	cmd := exec.Command(tool, append([]string{"--compat=tars2go"}, os.Args[1:]...)...)
	cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stdout, os.Stderr
	if err := cmd.Run(); err != nil {
		if e, ok := err.(*exec.ExitError); ok && e.ExitCode() > 0 {
			os.Exit(e.ExitCode())
		}
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
