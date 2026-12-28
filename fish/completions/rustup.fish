# Generate completions when first requested, not on every shell startup.
if command -q rustup
    rustup completions fish | source
end
