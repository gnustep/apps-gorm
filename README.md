# apps-gorm

[![Build status](https://github.com/gnustep/apps-gorm/actions/workflows/ci.yml/badge.svg)](https://github.com/gnustep/apps-gorm/actions/workflows/ci.yml)

## What Is Gorm?

Gorm is the GNUstep graphical interface builder.

- The name stands for Graphic Object Relationship Modeler (also commonly expanded as GNUstep Object Relationship Modeler).
- It is the GNUstep counterpart to the classic NeXTSTEP/OpenStep/Cocoa Interface Builder.
- It lets you design interface objects visually, wire outlets/actions, and save interface archives that GNUstep applications can load at runtime.

## Key Capabilities

- Visual editing of windows, panels, menus, controls, and custom views
- Property editing through inspectors
- Action/outlet connection modeling between objects
- Class management for custom classes, outlets, and actions
- Resource editing and management (for example images and sounds)
- Plugin/palette architecture for extensibility
- Import/export support through the command-line gormtool utility (strings, XLIFF, class metadata, archive conversion workflows)

## Repository Layout

Top-level modules are split so core functionality can be reused by other tools and apps:

- GormCore/: core framework and editor/inspector implementation
- InterfaceBuilder/: protocol and compatibility layer abstractions
- GormObjCHeaderParser/: Objective-C header parsing support used by class tooling
- Applications/: application targets, including the Gorm app
- Plugins/: plugin bundles for archive/loading support
- Tools/: command-line tooling, including gormtool
- Documentation/: texinfo manual sources, man page source, and documentation status notes

The aggregate build in GNUmakefile builds these as subprojects in this order:

1. InterfaceBuilder
2. GormObjCHeaderParser
3. GormCore
4. Plugins
5. Applications
6. Tools

## Requirements

To build and run Gorm, you need GNUstep core components installed:

- gnustep-make
- gnustep-base
- gnustep-gui
- gnustep-back

The build expects GNUSTEP_MAKEFILES to be available (normally provided by gnustep-config).

## Build And Install

From the repository root:

```sh
make
make install
```

Notes:

- GormCore (the framework/library) must be installed for Gorm.app to run correctly.
- The root post-build step copies plugins into GormCore framework resources.

## Continuous Integration

[GitHub Actions](.github/workflows/ci.yml) builds with Clang/libobjc2 and GCC/the GNU runtime on
Ubuntu 24.04 for pushes, pull requests, and manual runs. The
[dependency script](.github/scripts/build-gnustep.sh) pins and builds GNUstep
into an isolated prefix for each compiler. After sourcing that prefix's
GNUstep.sh, CI installs
the freshly built libraries and runs the aggregate test suite under Xvfb:

```sh
make
make install
xvfb-run -a make -C Tests check
```

The existing tests cover the document model, plugins, application components,
maintenance scripts, and the gormtool conversion matrix. Conversion checks
validate diagnostics and nonempty archives and reopen supported outputs in
separate processes, guarding against broken saves that return a successful
exit status. This is a baseline Linux build and regression check; it does not
cover other compilers/runtimes, interactive UI workflows, or the optional
Cappuccino runtime tests.

## Releases

CI prepares a **draft GitHub source release** when a tag such as `gorm-1_8_0`
is pushed, after both compiler jobs pass. The tag's three numeric components
must match the root `Version` file. Branch pushes, pull requests, and manual
workflow runs only build and test.

After updating `Version` and release notes as needed, reviewing the release
commit, and merging it, check out that commit with a clean working tree and run:

```sh
Scripts/release.sh --dry-run
Scripts/release.sh
```

The script reads the root `Version`, creates an annotated tag at `HEAD`, and
pushes only that tag to `origin`. Use `--remote NAME` to select another remote.
It rejects uncommitted changes, invalid versions, and local tags pointing to a
different commit. A failed push leaves the local tag available for retry; the
script never force-updates remote tags. `--dry-run` prints the intended action
without creating or pushing a tag. It does not test remote push permissions.

Install GNU Texinfo (`makeinfo`, supplied by the `texinfo` package on Debian
and Ubuntu) before running the script. Each run renders the Texinfo sources
into plain-text `README`, `NEWS`, `INSTALL`, and `ANNOUNCE`, using version values
from `Version`. Normal runs save these files and `version.texi` in
`Documentation/` and print the complete `ANNOUNCE` after a successful tag push
or publication. Dry runs render in a temporary directory and print the same
announcement without writing generated files to the checkout. Rendering errors
stop the release before any tag, push, or publication and leave existing text
documents intact.

These local generated files are ignored by Git so a retry or `--publish` still
has a clean working tree. The source tarball continues to contain the committed
Texinfo sources; this step does not add generated files to the archive.

The draft contains generated release notes, `gorm-1.8.0.tar.gz`, and
`gorm-1.8.0.tar.gz.sha256`. The tarball contains tracked sources from the tested
commit under `gorm-1.8.0/`. Verify the download with
`sha256sum -c gorm-1.8.0.tar.gz.sha256`, review the draft notes and assets in
GitHub Releases, then publish the draft when ready:

```sh
Scripts/release.sh --publish --dry-run
Scripts/release.sh --publish
```

Publishing requires an authenticated GitHub CLI (`gh`) and the same clean
checkout and remote used to start the release. The script checks that the
release is still a draft and both source assets are nonempty before publishing.
It does not wait for CI: run `--publish` after the tag workflow completes and you
have reviewed the draft. You can also publish directly in GitHub Releases.
No extra CI release secret is needed: only the release job receives `contents: write` for `GITHUB_TOKEN`.

If an upload fails, rerun the failed job in the tag's Actions run. Existing
draft assets can be replaced on retry; published releases are never overwritten.
Tag runs are not automatically cancelled by newer runs for the same tag.

Release regression tests run with `make -C Scripts/Tests check` and as part of
the aggregate CI suite. They package disposable Git repositories and use a fake
`gh` command to check archive contents, checksums, version/tag validation, draft
creation, retries, and published-release protection without publishing anything.
The release command tests also push to disposable local bare repositories to
verify annotated tags, custom remotes, retries, dry runs, and rejection of dirty
trees or conflicting tags. They render the actual Texinfo sources with
`makeinfo`, verify the displayed announcement and clean-tree behavior, and check
that rendering failures prevent tagging and publication. These checks exercise
real Git operations and mock
GitHub mutations to guard against releasing unintended sources or replacing an
existing release. These tests cover local release logic; GitHub permissions and actual uploads
still require a tag-triggered Actions run. AI-assisted contributions require
independent human review and disclosure as described in [POLICY_AI.md](POLICY_AI.md).

## Running Gorm

Typical launch methods:

```sh
gopen path/to/MyInterface.gorm
```

```sh
openapp Gorm
```

```sh
gopen -a Gorm
```

```sh
Gorm
```

Open an existing document directly:

```sh
Gorm path/to/MyInterface.gorm
```

## Interface Archive Formats

Gorm primarily works with interface archive documents and associated resources.

- .gorm: native Gorm document format
- .nib: legacy Interface Builder archive format support
- .xib: XML-based Interface Builder archive support

## gormtool (CLI)

gormtool is a command-line front end for selected Gorm document operations.
It loads a document, performs operations, optionally writes output, then exits.
It still initializes AppKit; archive conversion requires a working GNUstep GUI
backend and, with X11, a display (which can be provided by Xvfb).

Basic forms:

```sh
gormtool [options] inputfile
gormtool --read inputfile [options]
```

Important behavior:

- If --read is omitted, the last argument is treated as input.
- Operations that modify the in-memory document do not auto-save unless --write is also provided.

Common options:

- --read FILE: open input document
- --write FILE: write resulting document
- --import-strings-file FILE: import .strings translations
- --export-strings-file FILE: export localizable strings
- --export-xliff FILE: export XLIFF 1.2
- --import-xliff FILE: import XLIFF 1.2
- --source-language LANG: source language for XLIFF export
- --target-language LANG: optional target language for XLIFF export
- --import-class HEADER: import Objective-C class metadata from header
- --export-class CLASSNAME: export class interface/implementation files
- --output-path DIR: output directory for exported class files
- --objects, --connections, --classes: print document internals

Examples:

```sh
gormtool --export-strings-file Localizable.strings MyDocument.gorm
```

```sh
gormtool --read MyDocument.gorm --import-xliff MyDocument-fr.xliff --write MyDocument-fr.gorm
```

```sh
gormtool --read MyDocument.gorm --write MyDocument.xib
```

## Typical Workflow In Gorm

1. Create or open a .gorm document.
2. Add windows/views/controllers from palettes.
3. Configure properties using inspectors.
4. Define custom classes/actions/outlets as needed.
5. Wire outlets and actions between objects.
6. Add resources (images/sounds) and set references.
7. Save and load the archive from your GNUstep app at runtime.

## Documentation Map

Primary sources in this repository:

- [Application and framework architecture](Documentation/Architecture.md): component boundaries, host coupling, and development guidance
- Documentation/Gorm.texi: main manual source
- Documentation/gorm.1.in: man page source
- Documentation/install.texi: install requirements and build notes
- Documentation/news.texi: release/user-visible change notes
- Documentation/readme.texi: short overview summary
- Documentation/DOCUMENTATION_PROGRESS.md: API/header documentation tracking
- Documentation/DOCUMENTATION_SUMMARY.md: API documentation status summary

Additional manual/wiki entry point:

- <https://wiki.gnustep.org/index.php/Gorm_Manual>

## Project Status

Gorm is usable and stable.

Known long-term improvement areas include:

- Broader compatibility with newer Interface Builder behaviors
- Continued palette/editor expansion
- Ongoing API/header documentation completion

## Contributing

Contributions are welcome in all areas, especially:

- Bug fixes and regressions
- Documentation improvements
- New palettes/editors/inspectors
- Compatibility and archive import/export improvements

Please open issues and pull requests on GitHub:

- <https://github.com/gnustep/apps-gorm/issues>

You can also send feedback and patches to:

- <bug-gnustep@gnu.org>

## License

The Gorm application is distributed under the GNU General Public License,
version 3 or (at your option) any later version. See [COPYING](COPYING).

InterfaceBuilder, GormCore, GormObjCHeaderParser, and the format plugins are
distributed under the GNU Lesser General Public License, version 2.1 or
(at your option) any later version. See the license texts in
[InterfaceBuilder](InterfaceBuilder/COPYING.LIB), [GormCore](GormCore/COPYING.LIB),
[GormObjCHeaderParser](GormObjCHeaderParser/COPYING.LIB), and
[Plugins](Plugins/COPYING.LIB).

## Acknowledgements

- Icons: mostly by Andrew Lindsay; Gorm application icon by Jesse Ross.
- Code: GormViewKnobs.m adapted from code by Gerrit van Dyk.
