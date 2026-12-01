# GormCore tests

Build from the repository root, then run with GNUstep and a working GUI backend:

```sh
make
xvfb-run -a make -C GormCore/Tests check
```

The runner selects the checkout's framework and supporting libraries through
its include, link, and runtime library paths.

`documentServices.m` covers the boundary between document operations and host
policy. Two documents use opposing policies while a global delegate is present;
connection removal must honor each document's policy and preserve connector
identity when refused. Clearing the explicit policy tests the compatibility
path used by existing application delegates.

The metadata drag callback is checked for a `BOOL` return signature and an
explicit refusal of unsupported exports. This prevents a protocol mismatch
and an undefined return value from being interpreted as a successful drag.

Controlled wrapper builders and loaders exercise exceptions, rejected payloads,
missing input, invalid arguments, and successful retries. The tests verify
error results, editor reactivation, preservation of the pending archive upgrade
decision after construction failure, and caller-owned document registration.
These checks prevent global policy leakage, modal controller error handling,
and unusable editor state after a builder fails.

These controlled wrappers test service behavior, not archive fidelity. Run
[the gormtool conversion matrix](../../Tools/gormtool/Tests/README.md) for real
formats and fresh-process reopening, and the aggregate suite for plugin graph,
custom-class, geometry, and connection-identity regressions. Together these
checks cover the service migration and its compatibility with existing loaders
and builders; they do not establish support for unavailable runtimes or replace
manual verification of interactive workflows.

`objectInspector.m` loads the actual fallback inspector resource and exercises
its property table, value field, and apply/revert actions with an inherited fixture.
It covers every supported scalar encoding, full-width integer limits, double
precision, is-prefixed getters, mismatched signatures, write-only setters,
string whitespace, nil values, getter/setter exceptions, and selection clearing.
Invalid edits must call neither the setter nor the document touch hook; valid
edits must touch once and remain possible after an error. These checks guard
against ABI mismatches, truncation, silent invalid-input conversion, stale
selection state, and exceptions escaping into the event loop. The test prints
the loaded framework resource path so an installed copy cannot silently mask
the intended build. This is control-level coverage, not a substitute for an
interactive inspection workflow in the Gorm application.

Table coverage checks all three columns, values in unselected rows, isolated
getter errors, explicit unknown values, dependent-row refresh after edits,
and clearing rows and selection when switching objects. Together with the
existing scalar edit tests, this verifies that the new presentation preserves
the edit path and does not mutate the document just by displaying values.

`standaloneViews.m` opens a nonzero-origin top-level view with a button through
real document editors. It checks child-editor activation, mouse selection,
movement, resizing, copy/paste, deletion, and repeated deactivation/reactivation,
including host-window visibility and preservation of frame and autoresizing.
These checks catch ignored clicks, missing child editors, accidental geometry
changes, and a detached or hidden editing surface after saving. The test prints
the loaded framework path to identify the checkout under test.

A separate process decodes the deactivated graph and its action connector,
checking class, geometry, control title, and target identity. This catches editor
wrappers or temporary windows leaking into the archive and graph damage during
editor teardown. This is an unkeyed graph test, not a substitute for the format
conversion matrix or interactive checks of nested containers and palette drops.

Standalone appearance checks compare the host background with an ordinary
window and verify that plain views, custom view subclasses, and their editors
load the existing View icon from GormCore. These prevent a hard-coded background
and missing or unknown-object icons, including when a subclass belongs to a
separate bundle. Background equality is checked again after reactivation.

The stylized View icon is also checked for a 48-point/48-pixel footprint,
transparent corner padding, and an opaque center. Together with the resource
loading checks, these catch incorrect export density, missing alpha, blank
exports, and an icon that fails to load in the document viewer.

`connectorAppearance.m` also counts native window-order requests while a
connection stays stationary or moves. Visible segments must retain their
stacking while their geometry updates; hidden segments must still be ordered
in when shown again. This guards against the 20 ms connection timer repeatedly
restacking the desktop and making DockWM icons flash. Existing geometry,
color, and event-tracking checks cover continued segment rendering.

`connectionDragging.m` attaches a standalone root with nested views and a
control, then sends first-attempt Control-clicks through window hit testing.
It intercepts only AppKit's native drag boundary, checking the real selection,
connection source, pasteboard name, and local drag-image coordinates. Repeated
attempts and post-save editor reactivation are covered too. The initial graph
checks guard against unnamed descendants that cannot start a connection; the
input checks guard against Control-drags being consumed as marquee selection
or positioned using window coordinates. Native drag/drop and the Connections
inspector still require interactive verification.

`outletCollections.m` imports collection and scalar properties, checks inherited
metadata and duplicate prevention, and drives the real Connections inspector
through adding, disconnecting, and reconnecting members. For Gorm, NIB, and XIB,
it saves the graph and starts separate processes to reopen editable members.
Each format is also converted to all three formats. All outputs load in a
separate AppKit-only helper linked to the updated GUI library, without GormCore.
It checks both image-view identities, geometry, and a scalar outlet pointing to
the first member. Additional runtime loads verify window-template resolution and
File's Owner as a collection member in all three formats. A native Gorm round
trip also verifies a custom view subclass. These checks prevent last-member-only
assignment, leaked editor classes, lost collection metadata, unresolved templates,
and uneditable saves. General custom-view NIB/XIB round trips are not established
by this fixture.

An injected encoding exception checks restoration of connector identities,
endpoints and names. Rejected exports must leave the document saveable; rename
and removal must update collection metadata. These tests require GNUstep GUI
with `GSOutletCollectionConnector` and `IBOutletCollectionConnection` support.
The companion `libs-gui/Tests/gui/NSNibLoading/outletCollections.m` test covers
member accumulation, duplicate identity, ordinary outlets, and keyed/unkeyed
connector persistence.

When testing against an uninstalled GUI build, select its libraries at both link
and runtime (for example `ADDITIONAL_LDFLAGS=-L/path/to/libs-gui/Source/obj` and
`LD_LIBRARY_PATH`). Use a backend and resource bundles linked against the same
GUI and Base versions. A staged install with a temporary `GNUSTEP_CONFIG_FILE`
can isolate those resources without replacing the installed application. Set
`GORM_KEEP_COLLECTION_TEST_FILES=1` to retain the generated archive fixtures.
These tests do not establish Apple runtime/Xcode compatibility or replace a
manual Control-drag workflow in the application.
