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

## `sym`と`outlet`について

`src/my_discharge.nim`では、`sym`と`outlet`の両方に同じ`tp_outlet`型を使いますが、用途とデータは別です。

- `sym` — `C`条件から作られる「対称性の候補リスト」です。`checkCondition` が条件を記録し、`checkSymmetry` が `S`行で指定された候補を探して、対称性が成立するか検証します。`S`でその場合分けを閉めます。`nosym`は候補の件数です。
- `outlet` — `data/rules.txt`から読み込んで作る「outletルールの一覧」です。`checkHubcap` が初期化時に `readOutlets` を呼び出します。以後、`H`行の検証で各放電ルールを適用するために使われます。

両者の間でデータをコピーしたり受け渡したりはしません。共通なのはデータ構造と判定処理の一部であり、それぞれ独立して管理されています。
