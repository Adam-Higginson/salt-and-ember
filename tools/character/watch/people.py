"""Where everything is on each of the three: metres, facing -Y, feet on the floor. Their own left is +X.

Read off prepare.py's .blend with look.py and GRID. Finger points are (x, z) as seen from the front in
the pose the model came in; how deep each lies is found from the mesh."""

BRAM = dict(
    name="watch_bram",
    source="watch_veteran",
    height=1.68,
    # Trunk, from the hips up: (y, z) at each bone's foot, then the crown.
    trunk=dict(Hips=(0.030, 0.845), Spine02=(0.034, 0.935), Spine01=(0.036, 1.050), Spine=(0.036, 1.170),
               neck=(0.036, 1.365), Head=(0.030, 1.452), crown=(0.030, 1.660)),
    shoulder=((0.050, 0.036, 1.335), (0.218, 0.045, 1.318)),
    elbow=(0.332, 0.026, 1.118),
    wrist=(0.470, None, 0.915),
    # Knuckle, middle joint, last joint, tip.
    fingers=dict(
        Index=((0.536, 0.853), (0.569, 0.816), (0.589, 0.796), (0.601, 0.774)),
        Middle=((0.521, 0.836), (0.546, 0.789), (0.562, 0.769), (0.570, 0.740)),
        Ring=((0.499, 0.830), (0.512, 0.775), (0.521, 0.753), (0.529, 0.726)),
        Little=((0.476, 0.823), (0.473, 0.779), (0.474, 0.758), (0.479, 0.742)),
        Thumb=((0.492, 0.903), (0.533, 0.893), (0.566, 0.888), (0.592, 0.886)),
    ),
    hip=(0.105, 0.030, 0.815),
    knee=(0.152, 0.018, 0.455),
    ankle=(0.170, 0.045, 0.138),
    ball=(0.172, -0.072, 0.032),
    toe=(0.172, -0.190, 0.032),
    # Under the beard and the back curls, over the neck and the collar: (y, z), front to back.
    jaw_line=((-0.14, 1.400), (-0.06, 1.424), (-0.01, 1.452), (0.03, 1.457), (0.08, 1.455), (0.15, 1.446)),
    neck_radius=(0.082, 0.100),
    # Each eye: middle (x, z), half width, lid heights above and below, and how far the outer corner drops.
    eyes=dict(Left=dict(x=0.0312, z=1.5452, half=0.0152, up=0.0088, down=0.0052, drop=0.0005),
              Right=dict(x=-0.0366, z=1.5450, half=0.0172, up=0.0092, down=0.0058, drop=0.0035)),
    ball_radius=0.0170, iris=0.0072, iris_colour=(0.36, 0.47, 0.55),
    lid_room=(0.012, 0.009),
    # Mouth: half width, height in the middle, and how much lower the corners are.
    mouth=dict(half=0.030, z=1.4812, corner=-0.0040, hinge=(0.010, 1.515), open=10.5, skirt=0.030),
    brow=dict(x=(0.020, 0.058), z=1.577, tall=0.014, cap=(1.601, 4.5)),
    cheek=(0.052, 1.520), moustache=(0.045, 1.492),
    tris=dict(body=32000, hands=9000, back=8000, face=12000),
)

PEOPLE = dict(bram=BRAM)
