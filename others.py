#!/usr/bin/env python3
"""Turns what others.sh wrote down into one table, and checks the answers that are known.

Usage: others.py answer | no-answer
Ends with code 1 when a known answer came out wrong: then the run proves nothing.
"""
import csv
import re
import sys

ROLE = re.compile(r'^\[AX\w+\] ?')
PROGRAM = {'com.apple.installer': 'Installer', 'com.apple.coreservices.uiagent': 'macOS'}


def read(text):
    """Who showed a window first, and the words and buttons in it."""
    first = re.split(r'\nAfter a click on |\nPrograms with a window:', text)[0]
    who = re.search(r'Shown by (\S+):', first)
    lines = [ROLE.sub('', line).strip() for line in first[who.end():].splitlines()] if who else []
    buttons = [line for line in lines if re.fullmatch(r'\(.*\)( greyed out| blue)*', line)]
    words = [line for line in dict.fromkeys(lines) if line and line not in buttons]
    signed = re.search(r'\$ pkgutil --check-signature\n(?:Package .*\n)?\s*(.*)', text)
    quick = re.search(r'\$ spctl .*\n.*?(accepted|rejected|error.*)', text)
    return {'by': PROGRAM.get(who.group(1), who.group(1)) if who else 'no window', 'words': ' / '.join(words), 'buttons': ' '.join(buttons),
            'spctl': quick.group(1) if quick else '?', 'pkgutil': signed.group(1).replace('Status: ', '').strip() if signed else '?'}


if __name__ == '__main__':
    ask = sys.argv[1]
    with open('out/mac.txt', encoding='utf-8') as f:
        mac = f.read().strip().splitlines()
    found = {}
    print(f'## {mac[0]}\n\n' + '. '.join(mac[1:]) + '.\n')
    print('| File | What it is | Shown by | Words | Buttons | spctl | pkgutil |\n|---|---|---|---|---|---|---|')
    with open('others.tsv', encoding='utf-8') as f:
        for row in csv.DictReader(f, delimiter='\t'):
            try:
                with open(f"out/{row['name']}.txt", encoding='utf-8') as g:
                    r = found[row['name']] = read(g.read())
            except FileNotFoundError:
                continue
            cells = (row['name'], row['kind'], r['by'], r['words'], r['buttons'], r['spctl'], r['pkgutil'])
            print('| ' + ' | '.join(cell.replace('|', '/')[:420] for cell in cells) + ' |')
    known = {
        'the good one opens in Installer': found['attached']['by'] == 'Installer' and '(Continue)' in found['attached']['buttons'],
        'the unsigned one is stopped': found['unsigned']['by'] == 'macOS' and 'Not Opened' in found['unsigned']['words'],
        f"Apple's ticket server {'answers' if ask == 'answer' else 'does not answer'}": any(line.endswith('does not answer') for line in mac) == (ask == 'no-answer'),
    }
    print('\n**Known answers**\n')
    for text, ok in known.items():
        print(f"- {'right' if ok else 'WRONG'}: {text}")
    sys.exit(0 if all(known.values()) else 1)
