# Three original instrumentals. A3*4 = pick four sixteenths, A3-4 = let it ring, A3.2 = palm muted, A4>A2*16 = slide.
PH_E={4,5,8,9,11,0,2}; HUN_A={9,11,0,3,4,5,8,2}; PH_A={9,10,1,2,4,5,7}
SONGS=[
 dict(name='Last Reel at Sundown',bpm=174,root=40,scale=PH_E,order='AABACDBA',parts=dict(
  A=dict(beat='drive',pedal=1,ch='E F/E E E E Am E E',g='''E3*3 F3*3 E3*2 B2*3 C3*3 B2*2 | G#2*3 A2*3 G#2*2 F2*4 E2*4 | E3*3 F3*3 G#3*2 F3*3 E3*3 C3*2 | B2*8 E2*8 |
     E3*3 F3*3 E3*2 B2*3 C3*3 B2*2 | A2*3 B2*3 C3*2 D3*3 C3*3 A2*2 | G#3*3 F3*3 E3*2 C3*3 B2*3 G#2*2 | E2*12 E2>E3*4'''),
  B=dict(beat='surf',ch='Am Am E E F F E E',g='''A2*4 C3*4 E3*4 C3*4 | A2*4 E3*4 C3*4 A2*4 | E2*4 G#2*4 B2*4 G#2*4 | E2*4 B2*4 G#2*4 E2*4 | F2*4 A2*4 C3*4 A2*4 | F2*4 C3*4 A2*4 F2*4 | E2*4 G#2*4 B2*4 C3*4 | B2*4 G#2*4 F2*4 E2*4''',
     h='''A4-6 B4-2 C5-6 A4-2 | E5-4 D5-2 C5-2 B4-4 A4-4 | G#4-6 A4-2 B4-8 | B4-3 C5-3 B4-2 A4-2 G#4-2 F4-2 E4-2 | F4-4 A4-4 C5-6 A4-2 | F5-4 E5-2 D5-2 C5-4 A4-4 | B4-6 C5-2 B4-2 A4-2 G#4-2 F4-2 | E4-12 r4'''),
  C=dict(beat=['toms','toms','toms','toms','toms','toms',None,None],pedal=1,chop='none',stop=6,ch='E E E E E E E E',g='''E2.2 E2.2 F2.2 E2.2 r2 E2.2 G#2.2 F2.2 | E2.2 E2.2 F2.2 E2.2 r4 D3.2 C3.2 | E2.2 E2.2 F2.2 E2.2 r2 E2.2 G#2.2 F2.2 | E2.2 G#2.2 B2.2 D3.2 C3.2 B2.2 A2.2 G#2.2 |
     E3*2 E3*2 F3*2 E3*2 D3*2 E3*2 G#3*2 F3*2 | E3*2 G#3*2 B3*2 D4*2 C4*2 B3*2 A3*2 F3*2 | r16 | E4>E2*16'''),
  D=dict(beat='bell',ch='E E F F Am E/F E E',g='''B4*4 C5*2 B4*2 G#4*4 B4*4 | E5*6 D5*2 C5*4 B4*4 | A4*4 C5*4 F5*4 E5*2 D5*2 | C5*8 A4*8 | A4*3 B4*3 C5*2 E5*3 D5*3 C5*2 | B4*3 C5*3 B4*2 A4*3 G#4*3 F4*2 | E4*3 F4*3 G#4*2 A4*3 B4*3 C5*2 | B4*8 E5*8'''))),
 dict(name='Neon Undertow',bpm=188,root=45,scale=HUN_A,order='AADBACDB',parts=dict(
  A=dict(beat='surf',ch='Am Am F/Am Am Am Am/E F Am/E',g='''A2*4 A2*2 C3*2 B2*2 A2*2 G#2*4 | A2*4 A2*2 D#3*2 E3*8 | F3*4 E3*2 D#3*2 C3*2 D#3*2 E3*4 | C3*2 B2*2 A2*2 G#2*2 A2*8 |
     A2*4 A2*2 C3*2 B2*2 A2*2 G#2*4 | A2*2 C3*2 E3*2 A3*2 G#3*8 | F3*4 E3*2 D#3*2 C3*2 B2*2 D#3*2 C3*2 | A2*8 E2*4 G#2*4'''),
  B=dict(beat='drive',ch='Dm Am E Am Dm Am B E',g='''D3*4 F3*4 A3*4 F3*4 | A2*4 C3*4 E3*4 C3*4 | E2*4 G#2*4 B2*4 G#2*4 | A2*4 E3*4 C3*4 A2*4 | D3*4 A3*4 F3*4 D3*4 | A2*4 C3*4 E3*4 A3*4 | B2*4 D#3*4 F#3*4 D#3*4 | E2*8 E2>E3*8''',
     h='''F4-6 E4-2 D4-4 A4-4 | C5-6 B4-2 A4-8 | G#4-4 B4-4 E5-6 D5-2 | C5-4 B4-2 C5-2 A4-8 | D5-6 E5-2 F5-4 D5-4 | E5-6 C5-2 A4-8 | D#5-4 C5-4 B4-4 A4-4 | G#4-12 r4'''),
  C=dict(beat='toms',pedal=1,chop='none',ch='Am Am Am Am Am Am E E',g='''E3*2 A2*2 D#3*2 A2*2 D3*2 A2*2 C#3*2 A2*2 | C3*2 A2*2 B2*2 A2*2 A#2*2 A2*2 B2*2 C3*2 | E3*2 A2*2 D#3*2 A2*2 D3*2 A2*2 C#3*2 A2*2 | C3*2 A2*2 B2*2 A2*2 G#2*4 A2*4 |
     E4*2 A3*2 D#4*2 A3*2 D4*2 A3*2 C#4*2 A3*2 | C4*2 A3*2 B3*2 A3*2 G#3*4 A3*4 | E2*16 | E2*8 E2>E4*8'''),
  D=dict(beat='bell',ch='Am Am F E Am F Am E',g='''A4*4 C5*2 B4*2 A4*4 E4*4 | A4*4 B4*2 C5*2 D#5*4 E5*4 | F5*4 E5*2 D#5*2 C5*4 A4*4 | B4*4 G#4*4 E4*8 | A4*2 C5*2 E5*2 A5*2 G#5*4 E5*4 | F5*2 E5*2 D#5*2 C5*2 B4*2 C5*2 D#5*4 | E5*8 C5*8 | B4*4 D#5*4 E5*8'''))),
 dict(name='Buzzard Stomp',bpm=164,root=45,scale=PH_A,order='ABACDBAD',parts=dict(
  A=dict(beat='gallop',chop='gallop',ch='A A Gm/A A A A# Gm/A A#/A',g='''A2-2 A2-1 A2-1 C#3-2 D3-2 E3-2 E3-1 E3-1 F3-2 E3-2 | D3-2 D3-1 D3-1 C#3-2 A#2-2 A2-2 A2-1 A2-1 A2*4 | G3-2 G3-1 G3-1 F3-2 E3-2 F3-2 F3-1 F3-1 E3-2 C#3-2 | D3*2 E3*2 C#3*2 A#2*2 A2*8 |
     A2-2 A2-1 A2-1 C#3-2 D3-2 E3-2 E3-1 E3-1 F3-2 E3-2 | A#2-2 A#2-1 A#2-1 D3-2 F3-2 E3-2 E3-1 E3-1 D3-2 C#3-2 | G3*4 F3*4 E3*4 C#3*4 | A#2*4 C#3*4 A2*8'''),
  B=dict(beat='surf',ch='Dm Dm A A A# A# A A',g='''D3*4 F3*4 A3*4 F3*4 | D3*4 A3*4 F3*4 D3*4 | A2*4 C#3*4 E3*4 C#3*4 | A2*4 E3*4 C#3*4 A2*4 | A#2*4 D3*4 F3*4 D3*4 | A#2*4 F3*4 D3*4 A#2*4 | A2*4 C#3*4 E3*4 G3*4 | E3*4 C#3*4 A#2*4 A2*4''',
     h='''D5-3 D5-1 D5-2 E5-2 F5-4 D5-4 | A4-3 A4-1 D5-2 F5-2 E5-4 D5-4 | C#5-6 D5-2 E5-8 | E5-2 F5-2 E5-2 D5-2 C#5-4 A4-4 | A#4-3 A#4-1 D5-2 F5-2 G5-4 F5-4 | F5-2 E5-2 D5-4 A#4-8 | C#5-4 E5-4 D5-2 C#5-2 A#4-2 G4-2 | A4-12 r4'''),
  C=dict(beat='toms',pedal=1,chop='none',ch='A A A A A A Gm A',g='''A2.2 r2 A2.2 r2 A2.1 A2.1 C#3.2 D3.4 | E3*4 F3*4 E3*8 | A2.2 r2 A2.2 r2 A2.1 A2.1 C#3.2 D3.4 | C#3*4 A#2*4 A2*8 | E4*4 F4*4 E4*8 | D4*4 C#4*4 A#3*8 | G3*2 A#3*2 C#4*2 E4*2 G4*2 F4*2 E4*2 C#4*2 | A4>A2*16'''),
  D=dict(beat='drive',ch='A A Dm A A A#/A Gm A',g='''A4*4 A#4*4 A4*4 G4*4 | F4*4 E4*4 C#4*8 | D4*4 F4*4 A4*4 D5*4 | C#5*8 A4*8 | E5*3 F5*3 E5*2 D5*3 C#5*3 A#4*2 | D5*3 C#5*3 A#4*2 A4*8 | G4*2 A4*2 A#4*2 C#5*2 D5*2 E5*2 F5*2 G5*2 | E5*8 A5*8''',
     h='''A4-2 r14 | r16 | D5-2 r14 | E5-2 r6 C#5-8 | r16 | r16 | G4-2 r2 A#4-2 r2 D5-2 r2 F5-2 r2 | E5-12 r4''')))]
