# TarsGo

English | [简体中文](README.zh.md)

- Document：[TarsGo Document](https://doc.tarsyun.com/#/dev/tarsgo/README.md)
- Twitter: [@TarsCloud](https://twitter.com/TarsCloud)
- [Mailing List](https://groups.google.com/g/tars-foundation-information)

## About

- TarsGo is high performance RPC framework in Golang programing language using the tars protocol.
- Go has become popular for programming with the rise of containerization technology such as docker, k8s, and etcd.
- Go's goroutine concurrency mechanism means Go is very suitable for large-scale high-concurrency back-end server program development. The Go language has nearly C/C++ performance and near Python productivity.
- In Tencent, part of the existing C++ development team has gradually turned into Go developers. Tars, a widely used RPC framework, supports C++, Java, NodeJS, and PHP, and now Go. The combination with Go language has become a general trend. Therefore, in the voice of users, we launched TarsGo, and we have applied to Tencent map application, YingYongbao application, Internet plus and other projects.
- Learn more about the whole Tars architecture and design at [Introduction](https://doc.tarsyun.com/#/base/tars-intro.md).

## Quick start 

[Quick Start Guide](https://doc.tarsyun.com/#/hello-world/tarsgo.md).

## How to Contribute

[Contribution Guide](CONTRIBUTING.md).

See the [Go compiler preview guide](TARSC.md) for tars2go flags, module paths, Make and CMake.


### Install the IDL compiler

The build or generator installs the locked host compiler on demand. Set `TARSC_AUTO_INSTALL=0` to require an existing copy. To install manually, run `sh tars/tools/tars2go/scripts/install-tarsc.sh` or `.\tars\tools\tars2go\scripts\install-tarsc.ps1` in Windows PowerShell. The installer verifies the host tool against `tarsc.lock` and shares it through `~/.tars/versions` or `TARSC_CACHE_DIR`. For offline use, pass `--assets DIRECTORY` (PowerShell `-Assets DIRECTORY`) with the matching ZIP.

Set `TARSC_ASSETS_DIR` to the absolute directory containing the host ZIP. Both the CNB and lockfile names work. If the ZIP is missing, the installer can download it unless `TARSC_OFFLINE=1`. A checksum failure stops installation.

## TARS v1 Push Callback

Use `proxy.TarsSetPushCallback(handler)` for bytes or wrap a typed handler in `demo.NewPushNoticePushCallback(handler)` when the IDL defines PushNotice. The typed handler takes a struct pointer and a decode error. Register before subscribing and pass nil to unsubscribe. A context-aware servant can write the generated fields to a codec.Buffer and call `push.Send(ctx, buf.ToBytes())` from tars/protocol/push.
