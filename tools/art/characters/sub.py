"""Small exact replacements in a source file: every old text must occur exactly once."""
def sub(path, *pairs):
    s = open(path, encoding='utf8').read()
    for a, b in pairs:
        assert s.count(a) == 1, (s.count(a), a[:90]); s = s.replace(a, b)
    open(path, 'w', encoding='utf8', newline='\n').write(s)
