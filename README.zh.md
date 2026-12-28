# TarsGo

[English](README.md) | 简体中文
- 文档主页：[https://doc.tarsyun.com/](https://doc.tarsyun.com/#/dev/tarsgo/README.md)
- Twitter: [@TarsCloud](https://twitter.com/TarsCloud)
- [Mailing List](https://groups.google.com/g/tars-foundation-information)
- [官网](http://tarscloud.org/)
- [新闻](https://tarscloud.org/feed/newsroom)
- QQ 技术交流群群：515945105, 579079160(满), 669339903(满)
- 微信公众号: TarsCloud
- 微信 ID: TARS01
- [联系我们](https://tarscloud.org/about/contacts)

## 关于

- TarsGo是基于Golang编程语言使用Tars协议的高性能RPC框架。随着docker,k8s,etcd等容器化技术的兴起，Go语言变得流行起来。Go的goroutine并发机制使Go非常适合用于大规模高并发后端服务程序的开发。 Go语言具有接近C/C++的性能和接近python的生产力。在腾讯，一部分现有的C++开发人员正逐渐向Go转型，Tars作为广泛使用的RPC框架，现已支持C++/Java/Nodejs/Php，其与Go语言的结合已成为大势所趋。因此，在广大用户的呼声中我们推出了Tarsgo,并且已经将它应用于腾讯地图、应用宝、互联网+以及其他项目中。
- 关于Tars的整体架构和设计理念，请阅读 [Tars官方文档](https://doc.tarsyun.com/#/base/tars-intro.md)。

## 快速开始

请查看[相关文档](https://doc.tarsyun.com/#/hello-world/tarsgo.md)。

## 如何贡献

请先阅读[说明文档](CONTRIBUTING.md)。

参见 [Go 统一编译器预览指南](TARSC.zh.md)，了解 tars2go 参数、模块路径、Make 和 CMake 配置。


### 安装 IDL 编译器

构建或生成代码时默认按需安装锁定版本的编译器。设置环境变量 `TARSC_AUTO_INSTALL=0` 可仅使用已安装的工具。手动安装可执行 `sh tars/tools/tars2go/scripts/install-tarsc.sh`，Windows PowerShell 执行 `.\tars\tools\tars2go\scripts\install-tarsc.ps1`。脚本按 `tarsc.lock` 校验并安装当前主机的编译器。各项目共享 `~/.tars/versions` 或 `TARSC_CACHE_DIR`。离线时追加 `--assets 目录`（PowerShell 用 `-Assets 目录`），提供同批 ZIP。

将环境变量 `TARSC_ASSETS_DIR` 设为宿主机 ZIP 所在目录的绝对路径。CNB 原文件名和锁文件中的名称均可使用。缺包时默认尝试下载，设置 `TARSC_OFFLINE=1` 可禁止联网。校验失败会停止安装。

## TARS v1 Push Callback

以 PushNotice 为例，在订阅前调用 `proxy.TarsSetPushCallback(handler)` 接收字节。也可传入 `demo.NewPushNoticePushCallback(handler)`，此时 handler 接收结构体指针和解码错误。传 nil 注销。带 context 的服务端将结构体字段写入 codec.Buffer，再调用 tars/protocol/push 包的 `push.Send(ctx, buf.ToBytes())`。
