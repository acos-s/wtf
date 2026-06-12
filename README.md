# wtf - wally types fixer

A lightweight, [Lute](https://github.com/luau-lang/lute)-based utility that automatically re‑exports type definitions into [Wally](https://wally.run/) package link files.

Unlike [wally-package-types](https://github.com/JohnnyMorganz/wally-package-types) by JohnnyMorganz it properly supports files with `const` keywords. Also you can use `--string-requires` (or `-sr`) flag to replace roblox paths with string requires (might come in handy for people who need a package manager when using Luau runtimes)

## Usage

Install your Wally packages

```sh
wally install
# or if you use pesde 0.7.X with wally index
pesde install
```

Then run `wtf` on your packages directories (e.g., `Packages/`):

```sh
wtf Packages/
```

For more options, run:

```sh
wtf --help
```

## Building

First, ensure you have [mise](https://mise.jdx.dev/) installed on your system.

Then, follow these steps:

```sh
# clone the repository
git clone https://github.com/acos-s/wtf
cd wtf

# trust the local mise configuration (only needed once)
mise trust

# install all required tools
mise install

# compile the Luau source as 'wtf'
lute compile src/main.luau --output wtf
```

## Credits

- [howmanysmall/janitor-utilities](https://github.com/howmanysmall/janitor-utilities) (MIT) - base structure for the path resolver
- [ffrostfall/lunePackages](https://github.com/ffrostfall/lunePackages) (MIT) - colorful cli output library
- [luau-lang/lute](https://github.com/luau-lang/lute) (MIT) - runtime and cli parser library