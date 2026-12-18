#!/usr/bin/env python3
"""Unwrap CloudFormation templates saved as YAML-quoted strings."""
import glob
import yaml
import json


def unwrap(path):
    with open(path, "r", encoding="utf-8") as f:
        content = f.read()

    # The AWS CLI returned TemplateBody wrapped as a YAML scalar string.
    # safe_load unwraps it to the actual template string.
    try:
        template_str = yaml.safe_load(content)
    except yaml.YAMLError as exc:
        print(f"  {path}: could not unwrap YAML scalar: {exc}")
        return False

    if not isinstance(template_str, str):
        print(f"  {path}: unwrapped value is not a string (type={type(template_str).__name__}), skipping")
        return False

    # Try to parse the inner content. If it's JSON we may want to keep it as-is
    # to preserve formatting; if it's YAML we also keep it as-is to preserve
    # comments. The only thing we fix is the outer shell escaping newlines.
    with open(path, "w", encoding="utf-8") as f:
        f.write(template_str)
        if not template_str.endswith("\n"):
            f.write("\n")

    return True


def main():
    files = sorted(glob.glob("*.yml"))
    if not files:
        print("No .yml files found in current directory.")
        return

    for path in files:
        print(f"Fixing {path} ...")
        unwrap(path)

    print("Done.")


if __name__ == "__main__":
    main()
