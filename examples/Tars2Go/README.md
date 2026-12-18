# 支持include参数 和 单个tars协议文件定义多个module
```bash
cd ../../tars/tools/tars2go && go install && cd -
tars2go -include=base -outdir=tars-protocol -module demo demo.tars
# 或者
go run ../../tars/tools/tars2go/*.go -include=base -outdir=tars-protocol -module demo demo.tars
```

参见 [Go 统一编译器预览指南](../../TARSC.zh.md)，了解 tars2go 参数、模块路径、Make 和 CMake 配置。
