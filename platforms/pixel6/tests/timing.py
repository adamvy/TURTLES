"""Build-only timing variant. Keep the normal session protocol unchanged."""
from pathlib import Path
def change(name, edits):
    s=Path(name+'.t0').read_text()
    for a,b in edits:
        assert s.count(a)==1,a
        s=s.replace(a,b)
    Path('out/'+name+'-timed.t0').write_text(s)
change('enumerate', [('    | enableBulk !','    | ticks stamps 0 :@ enableBulk !'),
    ('  } if\n  size {','    ticks stamps 1 :@\n  } if\n  size {'),
    ('gadget .configured { | 0','gadget .configured { | ticks stamps 2 :@ 0')])
change('bulk', [('  ep 6 0 pageBase','  rxState 12 @ ! { | ticks stamps ep 2 - 5 * 3 + :@ } if\n  ep 6 0 pageBase'),
    ('  r 0 <','  rxState 12 @ ! { | ticks stamps ep 2 - 5 * 4 + :@ } if\n  r 0 <'),
    ('    | takeEvents','    | rxState 12 @ ! { | ticks stamps ep 2 - 5 * 5 + :@ } if\n    takeEvents'),
    ('    rxState 4 @ {','    rxState 12 @ ! { | ticks stamps ep 2 - 5 * 6 + :@ } if\n    rxState 4 @ {'),
    ('      | rxState 11 @','      | rxState 12 @ ! { | ticks stamps ep 2 - 5 * 7 + :@ } if\n      rxState 11 @'),
    ('    i 5 = consoleFlags 0 @ ! & { | idleWindow ! { | 0 stop<- } if } if\n','')])
change('session',[('op 3 >','op 4 >'),('      3 { | rx tx n consoleFlags 0 @ { | consoleFlags 0 @ () } { | numericLine } ifelse }','''      3 { | rx tx n consoleFlags 0 @ { | consoleFlags 0 @ () } { | numericLine } ifelse }
      4 { | id 7 = n ! & { | tx giveTiming } if }''')])
