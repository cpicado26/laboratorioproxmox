#!/usr/bin/env python3
# Escribe texto en la consola de una VM (como si se tecleara), con "qm sendkey".
# Uso: consola-teclear.py <vmid> "<texto>"   (\n = Enter). Útil cuando un nodo no tiene red.
# Los nodos usan teclado español (answer.toml: keyboard = "es"): los símbolos se envían con esa distribución.
import subprocess, sys
M = {' ':'spc','\n':'ret','-':'minus','=':'equal','.':'dot',',':'comma','/':'slash',';':'semicolon',
     "'":'apostrophe','[':'bracket_left',']':'bracket_right','\\':'backslash','`':'grave_accent','\t':'tab'}
S = {'!':'1','@':'2','#':'3','$':'4','%':'5','^':'6','&':'7','*':'8','(':'9',')':'0','_':'minus','+':'equal',
     ':':'semicolon','"':'apostrophe','<':'comma','>':'dot','?':'slash','{':'bracket_left','}':'bracket_right',
     '|':'backslash','~':'grave_accent'}
ES = {'-':'slash','/':'shift-7','=':'shift-0',':':'shift-dot',';':'shift-comma','_':'shift-slash',
      '|':'alt_r-1','>':'shift-less','<':'less','*':'shift-bracket_right','"':'shift-2','.':'dot',',':'comma',
      ' ':'spc','\n':'ret','$':'shift-4','&':'shift-6','(':'shift-8',')':'shift-9','+':'bracket_right'}
vm, txt = sys.argv[1], sys.argv[2].encode().decode('unicode_escape')
for c in txt:
    if c.isalpha() and c.isupper(): k = 'shift-' + c.lower()
    elif c.isalnum(): k = c
    elif c in ES: k = ES[c]
    elif c in M: k = M[c]
    elif c in S: k = 'shift-' + S[c]
    else: raise SystemExit(f'carácter no soportado: {c!r}')
    subprocess.run(['qm', 'sendkey', vm, k], check=True)
