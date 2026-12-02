# telemetry-serializers

Protobuf definitions shared by the telemetry projects. `main` and `dev` contain
the `.proto` files; the CI generates the code from them with the generator image
[`ghcr.io/eagletrt/serializers`](https://github.com/eagletrt/serializers) and
publishes it on `build` and `dev-build`. The same image generates it locally
with `make`, so everybody gets the same code without installing anything but
Docker.

## Two ways to use it

| Branch | What it contains | For |
|---|---|---|
| `build` (from `main`), `dev-build` (from `dev`) | the generated wrappers (C++ and Python), the CMake project, the protos, the JSON Schemas and `PROTOBUF_VERSION` | projects that take the wrappers ready-made |
| `main`, `dev` | only the `.proto` files and the Makefile | working on the protos, and generating the code yourself with `make` |

Both are produced by the same generator image, so they contain the same code.

In both cases the `.pb.h`/`.pb.cc` files (C++) and the `_pb2.py` modules
(Python) must come from **the same protobuf release as the project's protobuf
library**, the one in `PROTOBUF_VERSION` (currently **36.2**):

| | Version to use |
|---|---|
| Python | `protobuf==7.36.2` |
| C++ with vcpkg | `protobuf` `7.36.2`, `abseil` `20260107.1`, `utf8-range` `7.36.2` (vcpkg `overrides`) |

The generated `CMakeLists.txt` checks it: if the project uses another protobuf,
the configuration stops with a message that says which version to use.

### From `build` / `dev-build`

```sh
git submodule add -b dev-build git@github.com:eagletrt/telemetry-serializers.git lib/thirdparty/serializers
```

The project compiles the protos in the submodule's `proto/` with its own
protoc (e.g. the one from vcpkg, as `telemetry-app` does), and links the
`serializers` target of the submodule's `CMakeLists.txt`. Python projects
generate the `_pb2` modules from the same `proto/` folder.

### From `main` / `dev`, with make

```sh
git submodule add -b dev git@github.com:eagletrt/telemetry-serializers.git lib/external/serializers
make -C lib/external/serializers generate
```

Docker is the only requirement. The code is written in `generate/`, in the
root of **your project** (not inside the submodule). Add `generate/` to your
`.gitignore`.

| Command | What it does |
|---|---|
| `make -C lib/external/serializers python` | Python wrappers with their `_pb2.py` modules and `.pyi` stubs, in `generate/python/py`. Put that folder in `sys.path`: `from can.can_send import CanSendMessage` |
| `make -C lib/external/serializers cpp` | C++ wrappers with their `.pb.h`/`.pb.cc` files and `CMakeLists.txt`, in `generate/cpp`, compiled once inside the image to check them. Use it with `add_subdirectory(generate/cpp)` and link `serializers` |
| `make -C lib/external/serializers generate` | both |
| `make -C lib/external/serializers watch` | regenerates every time a `.proto` changes. `WATCH=python` or `WATCH=cpp` for one language only (`cpp` compiles everything, so it takes longer) |
| `make -C lib/external/serializers check` | generates, runs the Python tests and compiles the C++ code, like the CI |
| `make -C lib/external/serializers lint` | runs `buf lint` |
| `make -C lib/external/serializers clean` | removes the generated files (files you added stay) |

`OUT=some/dir` changes the output folder: a relative path is relative to the
root of your project, not to the submodule. The generator refuses a non-empty
folder that it did not create, so pointing `OUT` at the wrong place cannot
overwrite your files; `FORCE=1` writes into it anyway. Only the files listed in
`.serializers-manifest` (the ones a previous run wrote) are ever deleted. The
generator version is the one in `SERIALIZERS_VERSION`.

### In a service's Docker build

```dockerfile
# Required: without --build-arg the build fails with "invalid reference format".
ARG SERIALIZERS_VERSION
FROM ghcr.io/eagletrt/serializers:${SERIALIZERS_VERSION} AS codegen
COPY lib/external/serializers/proto /in
RUN serializers python --out /out

FROM python:3.14-slim
COPY --from=codegen /out/py /app/generated
```

Pass the version from the submodule, so it is defined in one place only:

```sh
docker build --build-arg SERIALIZERS_VERSION=$(cat lib/external/serializers/SERIALIZERS_VERSION) .
```

The submodule must be checked out in the build context: in CI, use
`actions/checkout` with `submodules: true` (or `recursive`).

## Supported systems

Everything runs in Docker, so what matters is the host that runs `make` and
`docker`:

| System | `make generate`, `make python`, `make cpp` |
|---|---|
| Linux (Ubuntu, Debian, ...), x86_64 and ARM | yes |
| macOS, Intel and Apple Silicon | yes (the image has both variants) |
| Windows with WSL2 (Ubuntu), run the commands inside WSL | yes, same as Linux |
| Windows without WSL | use the `docker run` command below |
| Linux with SELinux (Fedora, RHEL) | `make generate SELINUX=1` |

On Windows without `make`, from PowerShell in the root of your project:

```powershell
$v = (Get-Content lib/external/serializers/SERIALIZERS_VERSION).Trim()
docker run --rm `
  -v "${PWD}/lib/external/serializers/proto:/in:ro" `
  -v "${PWD}/generate/python:/out" `
  ghcr.io/eagletrt/serializers:$v python
```

Docker Desktop (Windows, macOS) or Docker Engine (Linux) is required. If the
repository is checked out on Windows, `.gitattributes` keeps the line endings
as LF; do not override it.

## Versions

- This repository is versioned with semver tags (`v1.2.0`). Projects pin the
  submodule to a tag. A change that removes or renumbers a field is a major
  version.
- These tags version the **protos**; `SERIALIZERS_VERSION` versions the
  **generator image** (the tags of `eagletrt/serializers`). The two numbers
  are independent, even if both start at `1.0.0`.
- Releasing: after merging into `main`, tag the merge commit and push the tag
  (`git tag v1.3.0 && git push origin v1.3.0`). A pull request merged with the
  `buf skip breaking` label requires a new major version.
- `SERIALIZERS_VERSION` holds the version of the generator image that goes with
  these protos. It is the only place where it is written: the Makefile and the
  CI read it from there. To upgrade the generator, change that file in a pull
  request.
- The generator image also fixes the **protobuf release** (`PROTOBUF_VERSION`
  in the generated code; 36.2 with generator `1.1.0`). A new generator version
  can bring a new protobuf release: then every project that uses the code must
  move to it too (vcpkg overrides, `requirements.txt`), so write it in the pull
  request that changes `SERIALIZERS_VERSION`.

## CI

`.github/workflows/ci.yaml` runs on every pull request and on pushes to `main`
and `dev`:

- `buf lint`, with the rules in `buf.yaml`;
- `buf breaking` against the base branch (pull requests). For an intentional
  breaking change add the `buf skip breaking` label to the pull request;
- the generator image in `check` mode: it generates the code, runs the
  generated Python tests and compiles the C++ code;
- on pushes to `main` and `dev`, and only if the checks above pass, the
  generator image writes the code and it is committed on `build` (from `main`)
  or `dev-build` (from `dev`). Nothing is published from a pull request or from
  a push that breaks the protos.

The same checks run locally with `make lint` and `make check`.
