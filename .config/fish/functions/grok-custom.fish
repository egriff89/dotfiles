function grok-custom -d "Select a custom model from ~/.grok/config.toml with fzf and run grok"
    set -l config_file "$HOME/.grok/config.toml"
    if set -q GROK_HOME
        set config_file "$GROK_HOME/config.toml"
    end

    if not test -f "$config_file"
        echo "grok-custom: config not found: $config_file" >&2
        return 1
    end

    set -l list_only 0
    if test (count $argv) -gt 0; and contains -- "$argv[1]" -l --list
        set list_only 1
    end

    set -l use_color 1
    if test $list_only -eq 1; and not isatty stdout
        set use_color 0
    end

    set -l lines (python3 -c '
import sys, tomllib
from pathlib import Path

config_path = Path(sys.argv[1])
use_color = sys.argv[2] == "1"

data = tomllib.loads(config_path.read_text(encoding="utf-8"))
models = data.get("model", {})

rows = []
for key, cfg in models.items():
    if not isinstance(cfg, dict):
        continue
    name = str(cfg.get("name") or key)
    rows.append((key, name))

if not rows:
    sys.exit(0)

width = max(len(name) for _, name in rows)
for key, name in rows:
    if use_color:
        print(f"{key}\t{name:<{width}}  \033[2m{key}\033[0m")
    else:
        print(f"{key}\t{name:<{width}}  {key}")
' "$config_file" "$use_color")

    if test $status -ne 0
        echo "grok-custom: failed to parse $config_file" >&2
        return 1
    end

    if test (count $lines) -eq 0
        echo "grok-custom: no custom models found in $config_file" >&2
        return 1
    end

    if test $list_only -eq 1
        for line in $lines
            set -l parts (string split -m 1 \t -- $line)
            echo $parts[2]
        end
        return 0
    end

    if not command -q fzf
        echo "grok-custom: fzf is required" >&2
        return 1
    end

    set -l selection (printf '%s\n' $lines | fzf \
        --ansi \
        --delimiter='\t' \
        --with-nth=2 \
        --height=~40% \
        --layout=reverse \
        --border \
        --prompt="grok model > ")

    if test -z "$selection"
        return 0
    end

    set -l model (string split -m 1 \t -- $selection)[1]
    grok -m "$model" $argv
end
