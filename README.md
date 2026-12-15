# Spec Environment Content Data Schema

JSON Schemas for the record a Kaptain environment or run-platform build
ships of what it deploys.


## What is environment content data?

When Kaptain builds an environment (`kubernetes-run-environment`) or a
run-platform (`kubernetes-run-platform-meta-environment`), it adds to the
set of manifests a record of everything in that set, so that other things
can judge the cluster against it.

The record is ConfigMaps in the run's own namespace:

- **One index**, `kaptain-environment-content-data`. It says which run this
  is and at what version, and names every part. That is all: it exists to
  bind the parts into one thing, since the record may not fit in one
  ConfigMap.
- **One or more parts**, `kaptain-environment-content-data-<n>-<checksum>`.
  Each holds whole units with every resource in them. Everything about what
  the run contains is here.

Both keep their document under the key `content-data.yaml`.

A part's name carries a checksum of the part, so one name is only ever one
content. A reader goes from the index to the parts it names and never finds
them any other way.


## The schemas

| Schema                                       | For                       |
|----------------------------------------------|---------------------------|
| `spec-environment-content-data-schema-index` | The document in the index |
| `spec-environment-content-data-schema-part`  | The document in a part    |

A document's `apiVersion` says which of the two it is, and the version of
these schemas it was written to:

- `kaptain.org/environment-content-data-index/<version>` for the index
- `kaptain.org/environment-content-data-part/<version>` for a part

Each schema accepts its own name at its own version only. A reader that
meets a version it does not know should stop, not guess.

Versions have two parts. A change to either schema is a new version of both.


## Usage

Validate a document against its schema:

```bash
check-jsonschema --schemafile spec-environment-content-data-schema-index-1.1.yaml index.yaml
check-jsonschema --schemafile spec-environment-content-data-schema-part-1.1.yaml part.yaml
```


## Structure

```
src/specs/
  spec-environment-content-data-schema-index.yaml   # The index schema
  spec-environment-content-data-schema-part.yaml    # The part schema
src/examples/
  index.yaml                                        # A whole index
  part.yaml                                         # A whole part, every field in use
  invalid/                                          # One file per rule, each broken once
.github/bin/
  verify-schemas-on-examples.bash                   # Build hook: examples against schemas
```

The schemas and the examples carry a `${Version}` token that the build
fills in.

Every build checks that the examples in `src/examples` are accepted and that
every one in `src/examples/invalid` is refused. A new rule in a schema gets
an invalid example that breaks it, so the build proves the rule is there.
