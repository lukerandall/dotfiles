# Generate completions when first requested, not on every shell startup.
if command -q acli
    acli completion fish | source
end
