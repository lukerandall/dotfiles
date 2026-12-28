# Generate completions when first requested, not on every shell startup.
if command -q fx
    fx --comp fish | source
end
