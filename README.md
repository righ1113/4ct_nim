# 4CT Nim

NimからC実装を呼び出す放電証明チェッカーです。

プロジェクトルートでビルドします。

```sh
make build
make run DEG=5
make run DEG=7
```

またはNimbleを使用します。

```sh
nimble build
./build/my_discharge 5
```

AddressSanitizer/UndefinedBehaviorSanitizer付きでビルドする場合:

```sh
make sanitize
ASAN_OPTIONS=detect_leaks=1 ./build/my_discharge_san 5
ASAN_OPTIONS=detect_leaks=1 ./build/my_discharge_san 7
```

実行時のカレントディレクトリはプロジェクトルートである必要があります。
