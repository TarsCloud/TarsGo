# Use tarsc with Go (preview)

Run from the TarsGo root with Go 1.16+ on a supported host. The launcher embeds the lock and installation scripts only. Install the updated launcher to keep existing `//go:generate tars2go ...` directives. For generation alone, run `"$TARSC_EXECUTABLE" --compat=tars2go` directly without installing Go.

The launcher installs tarsc on demand. Set `TARSC_AUTO_INSTALL=0` to disable this or preinstall offline with `tars2go --install-tarsc --assets DIRECTORY`.

```sh
unset TARSC_EXECUTABLE TARSC_BIN
(cd tars/tools/tars2go && go install .)
export PATH="${GOBIN:-$(go env GOPATH)/bin}:$PATH"
(cd examples/Tars2Go && tars2go -include=base -outdir=tars-protocol -module demo demo.tars)
(cd examples/EchoTestServer && make TARSBUILD)
```

- In compatibility mode, use `-include=base` for IDL lookup and repeat `-I example.org/api/base` for Go import mappings. Native `tarsc --go_out` uses `-I` for IDL lookup.
- `-module demo -outdir=tars-protocol` produces imports under `demo/tars-protocol`. Existing `-module-cycle`, `-without-trace` and `-add-servant=false` flags work here.
- Refresh any copied hack scripts. Make reads the environment above. CMake also accepts `-DTARSC_EXECUTABLE=/absolute/path/to/tarsc`. Both invoke the selected compiler directly.
- Use only one of `TARSC_EXECUTABLE` and its alias `TARSC_BIN`. Avoid pointing it at the launcher itself. Unset both variables to search PATH and the shared cache. Pin the previous tool module if you import retired generator packages.
