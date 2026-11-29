# picoruby-sinatra-covers

Sinatra 4.2.1 の `Sinatra::Base` を PicoRuby 上で動かすための mrbgem です。
名前は、PicoRuby が Sinatra を cover することと、楽曲の cover を掛けています。

現在の最小スコープは次のとおりです。

- `Sinatra::Base` の modular style
- GET / POST と Mustermann による named parameter
- query string と `application/x-www-form-urlencoded`
- 文字列、status、headers からなる Rack response
- 404 response
- `sinatra/json`互換の JSON response helper

session、Rack Protection、template engine、static files、self-hosted server はまだ対象外です。
とくに session は明示的に `false` にしています。

## Dependencies

- PicoRuby
- `udzura/mruby-rack`
- `udzura/mruby-mustermann`
- Sinatra 4.2.1（git submodule）

アプリケーション側の build config では、この mgem だけを追加します。

```ruby
conf.gem github: "udzura/picoruby-sinatra-covers"
```

`mruby-rack` と `mruby-mustermann` は GitHub から、必要な mruby 標準 mgem は
PicoRuby 内の mruby checkout から自動解決します。
Cloudflare Worker では PicoRuby 同梱の `picoruby-json` を使います。
ホストビルドの `mruby-json` は固定リビジョンで自動解決します。別のrevisionを試す場合だけ、
先に `conf.gem gemdir: "/path/to/mruby-json"` を追加してください。

Sinatra の `process_route` は、ルートで発生した例外を引数なしの `raise` で再送出します。
この処理には PicoRuby が submodule で固定する [mruby-compiler2 の `$!` 対応](https://github.com/picoruby/mruby-compiler2/commit/17370ad4fc9e2d600f40988cf4dbc1530c530167) と
[mruby VM の再送出対応](https://github.com/mruby/mruby/commit/c05a266a5670ddc92a34b8f28545aa44caa5706d) を使います。

## Example

```ruby
class App < Sinatra::Base
  get "/hello/:name" do
    "Hello, #{params[:name]}"
  end
end
```

Worker adapter には通常の Rack app と同じく `App` を登録します。

### JSON responses

`sinatra/json`と同じく、`json` helperで`application/json` responseを返せます。
デフォルトの encoder は `JSON.generate` を呼び出します。

```ruby
get "/api/version" do
  json name: "PicoRuby", version: 1
end
```

`content_type:`、`json_encoder:` による上書きも使えます。Yajl templateや JSON parsing
はまだ対象外です。

## Test

隣接する PicoRuby、`mruby-rack`、`mruby-mustermann` checkout を使い、実際の
PicoRuby `mruby` をビルドして smoke test を実行します。

```sh
git submodule update --init --recursive
rake test
```

checkout の場所が異なる場合は `PICORUBY_ROOT`、`MRUBY_RACK_ROOT`、
`MRUBY_MUSTERMANN_ROOT` を設定してください。

## HTTP compatibility covers

`covers/` には、同じ Sinatra application と同じ Ruby assertion を複数の
runtime に対して実行する互換性テストを収録しています。application とscenarioは
同じ名前で対応し、現在は `covers/app/basic.rb` と
`covers/scenarios/basic.rb` に routing、named parameter、form parameter、
response status/header、404 の基本ケースを収録しています。

CRuby + Sinatra 4.2.1 を基準実装として実行するには、依存を準備してから
次を実行します。

```sh
BUNDLE_GEMFILE=covers/Gemfile bundle install
rake covers:cruby
```

PicoRuby Worker に対して実行する場合、`covers/backends/worker/` がWasm build、
Ruby bytecode生成、Wrangler起動を担います。Worker mgemは検証済みのGitHub revisionに
固定して解決するため、spike checkoutは不要です。

```sh
npm ci --prefix covers/backends/worker
PICORUBY_ROOT=/absolute/path/to/picoruby \
rake covers:worker
```

複数のcoverを続けて実行するときは、CIと同様にruntimeを一度だけビルドして再利用できます。
各coverでは選択したappのbytecodeを生成し直し、serverも個別に起動・停止します。

```sh
export PICORUBY_ROOT=/absolute/path/to/picoruby
rake covers:worker:runtime
COVER_SCENARIO=basic  rake covers:worker:run
COVER_SCENARIO=errors rake covers:worker:run
COVER_SCENARIO=json   rake covers:worker:run
```

Worker covers choose an available local port for each run. To use a fixed port
while debugging, set `WORKER_PORT` (for example, `WORKER_PORT=8788 rake
covers:worker:run`); the backend also accepts `WORKER_PORT=8788 npm run dev`.

`covers:worker:run` はruntimeを再ビルドしません。PicoRuby、mgem、Sinatra本体や
build configを変更した場合は `covers:worker:runtime` を再実行してください。
通常の `covers:worker` は毎回runtimeビルドを含みます。

実行するcoverは `COVER_SCENARIO` で選択します。たとえば `routing` を追加する場合は、
`covers/app/routing.rb` と `covers/scenarios/routing.rb` を作成し、次のように
それぞれのruntimeへ同じシナリオを実行できます。

```sh
COVER_SCENARIO=routing rake covers:cruby

COVER_SCENARIO=routing PICORUBY_ROOT=/absolute/path/to/picoruby \
rake covers:worker
```

起動済みのserverだけを検証する場合、scenarioは引数で直接指定できます。

```sh
BASE_URL=http://127.0.0.1:9292 ruby covers/verify.rb routing
```

開発中のWorker mgemを検証する場合だけ、
`PICORUBY_WORKER_WASM_GEM_DIR=/absolute/path/to/picoruby-cloudflare-worker-wasm`
でGitHub固定をローカルcheckoutに置き換えられます。

どちらの runbook も選択したapplicationでserverをbackground起動し、対応する
scenarioだけを `covers/verify.rb` で実行して、終了時にserverを停止します。
runtime固有の差は `covers/backends/` とrunbookだけに閉じ込めます。
