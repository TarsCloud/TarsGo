# Go 使用统一编译器（预览）

从 TarsGo 根目录使用 Go 1.16+ 构建。启动器只嵌入锁文件和安装脚本。已有项目可沿用 `//go:generate tars2go ...`，先安装本版本的启动器。仅生成代码时也可直接调用 `"$TARSC_EXECUTABLE" --compat=tars2go`，无需安装 Go。

首次调用 `tars2go` 会按需安装编译器。用 `TARSC_AUTO_INSTALL=0` 禁用自动安装，或用 `tars2go --install-tarsc --assets 目录` 预装离线包。

```sh
unset TARSC_EXECUTABLE TARSC_BIN
(cd tars/tools/tars2go && go install .)
export PATH="${GOBIN:-$(go env GOPATH)/bin}:$PATH"
(cd examples/Tars2Go && tars2go -include=base -outdir=tars-protocol -module demo demo.tars)
(cd examples/EchoTestServer && make TARSBUILD)
```

- 兼容入口用 `-include=base` 查找 IDL，用可重复的 `-I example.org/api/base` 指定 Go 导入路径。原生 `tarsc --go_out` 的 `-I` 用来查找 IDL。
- `-module demo -outdir=tars-protocol` 生成以 `demo/tars-protocol` 开头的导入路径。可继续使用 `-module-cycle`、`-without-trace` 和 `-add-servant=false`。
- 更新项目内复制的 hack 脚本。Makefile 可直接使用上述环境变量，CMake 也可传 `-DTARSC_EXECUTABLE=/absolute/path/to/tarsc`。配置后两者直接调用编译器。
- 可改用 `TARSC_BIN`。只设置一个变量，避免指向启动器自身。取消两个变量后使用 PATH 或共享缓存。直接导入已删除生成器子包的项目需固定旧版工具模块。
