# riptide-pkgs

<!-- cspell:ignore pkgs -->

The index of the packages that [RIPTIDE](https://github.com/riptide-editor/riptide) can install at run time: language servers, themes, fonts, shells and clang-tidy, which it does not carry itself. It is a git repository and not a service, as Zed's extensions, Sublime Text's Package Control channel and winget's manifests are kept: one manifest per package and version, saying where its file is, its SHA-256 and what it gives. The files stay where their authors publish them (but clang-tidy, which LLVM publishes only inside its whole toolchain: riptide-editor's [`clang-tidy`](https://github.com/riptide-editor/clang-tidy) repackages it); RIPTIDE reads the manifests, downloads what the user asks for, and installs it only if its hash is the manifest's.

RIPTIDE's design says what a package is and how RIPTIDE installs it: [Packages](https://github.com/riptide-editor/riptide/blob/dev/docs/design.md#packages).

## Layout

```text
packages/
  NAME/
    VERSION.riptide_package
```

The folder is the package's name and the file name its version, as the manifest says them: `packages/zls/0.17.1.riptide_package`. A new version is a new file beside the others; a published version's file is not changed, except to take it out.

## Adding a manifest

1. Copy a manifest of the same kind (`packages/zls/0.17.1.riptide_package` for a language server, `packages/noto-sans-jp/2.4.0.riptide_package` for a font, `packages/powershell/7.7.1.riptide_package` for a shell, `packages/clang-tidy/23.1.0.riptide_package` for clang-tidy) to `packages/NAME/VERSION.riptide_package`, and fill in its fields: its name (lowercase letters, digits and `-`), version (`MAJOR.MINOR.PATCH`), title, description, homepage, license (SPDX), the oldest RIPTIDE that reads it, a `download` per platform (`x86_64-windows`, or `any` for a file that is the same everywhere) with the file's `https://` address, its SHA-256, its size in bytes and its format (`zip` or `file`), and what it gives (`language_server`, `theme`, `font`, `terminal_profile` or `clang_tidy`).
2. Take the SHA-256 and the size from the release page where it states them (GitHub shows each release file's digest), or from the file itself: `sha256sum FILE`. A manifest names a published release file that is not replaced afterward, or a file of the author's repository by the commit it is in (never by a branch); the hash pins exactly that file.
3. For a new package, add a line to `tools/tracks.txt`, which says where its new releases are looked for.
4. Check it as CI will, with RIPTIDE built from its sources: `riptide package check packages`.
5. Open a pull request into `dev`. CI checks every manifest; a person reviews what it points to. `main`, which RIPTIDE reads, takes `dev` through a standing pull request that emanspeaks merges.

## New releases

Each week the workflow [Updates](.github/workflows/updates.yml) looks for a newer release of every package and files an issue for each one found, with the manifest it would have. It adds nothing by itself. `bash tools/updates.sh` (with `gh`) says the same at any time, and `bash tools/updates.sh --manifest NAME` prints the manifest.

## License

MIT, see [`LICENSE`](LICENSE). The packages the manifests point to have their own licenses, which each manifest names.
