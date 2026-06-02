# dsmanifest

Hash dataset shards into a manifest so a training run can be reproduced
from bytes instead of filenames. Re-running `verify` reports missing or
changed shards and exits non-zero.

```sh
bin/dsmanifest scan --config config/dsmanifest.toml
bin/dsmanifest verify --config config/dsmanifest.toml
```

`data_dir` and `manifest` are the only required config keys; both can be
overridden with `--data` and `--out`. Tests: `tests/run.sh`.
