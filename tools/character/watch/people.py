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

SARR = dict(
    name="watch_sarr",
    source="watch_commander",
    height=1.74,
    trunk=dict(Hips=(-0.035, 0.930), Spine02=(-0.040, 1.010), Spine01=(-0.045, 1.115), Spine=(-0.035, 1.240),
               neck=(-0.010, 1.455), Head=(-0.030, 1.545), crown=(-0.030, 1.735)),
    shoulder=((0.045, -0.015, 1.415), (0.156, -0.017, 1.395)),
    elbow=(0.272, -0.026, 1.204),
    wrist=(0.4206, None, 0.9994),
    fingers=dict(
        Index=((0.501, 0.9326), (0.518, 0.914), (0.532, 0.8966), (0.545, 0.877)),
        Middle=((0.4857, 0.9206), (0.5005, 0.8914), (0.515, 0.869), (0.525, 0.845)),
        Ring=((0.4617, 0.910), (0.4754, 0.881), (0.4847, 0.8606), (0.4936, 0.8355)),
        Little=((0.441, 0.910), (0.4456, 0.881), (0.4497, 0.862), (0.4538, 0.8445)),
        Thumb=((0.4394, 0.9857), (0.482, 0.982), (0.508, 0.970), (0.542, 0.967)),
    ),
    hip=(0.095, -0.025, 0.900),
    knee=(0.110, -0.012, 0.500),
    ankle=(0.155, 0.015, 0.130),
    ball=(0.157, -0.100, 0.032),
    toe=(0.158, -0.210, 0.032),
    # Under the chin, over the standing collar, and down behind it for the knot of hair.
    jaw_line=((-0.14, 1.524), (-0.088, 1.524), (-0.064, 1.547), (-0.02, 1.552), (0.037, 1.549), (0.046, 1.515),
              (0.15, 1.508)),
    neck_radius=(0.060, 0.080),
    front=-0.070,
    eyes=dict(Left=dict(x=0.0320, z=1.6243, half=0.0143, up=0.0058, down=0.0070, drop=-0.0045),
              Right=dict(x=-0.0317, z=1.6243, half=0.0150, up=0.0056, down=0.0078, drop=-0.0035)),
    ball_radius=0.0165, iris=0.0086, iris_colour=(0.33, 0.21, 0.13),
    lid_room=(0.010, 0.008),
    mouth=dict(half=0.0228, z=1.5667, corner=-0.0010, hinge=(-0.055, 1.600), open=9.0, skirt=0.030, front=-0.100),
    brow=dict(x=(0.014, 0.054), z=1.645, tall=0.011, cap=(1.680, 0.0)),
    cheek=(0.042, 1.598),
    # The coat's skirt: where it leaves the hips, its foot, and how near a leg's bones is leg and not coat.
    coat=dict(top=0.930, free=0.780, foot=0.240, leg=0.090, shin=0.52),
    tris=dict(body=36000, hands=9000, back=8000, face=12000),
)

WILF = dict(
    name="watch_wilf",
    source="watch_recruit",
    height=1.80,
    trunk=dict(Hips=(0.010, 0.930), Spine02=(0.012, 1.010), Spine01=(0.015, 1.120), Spine=(0.020, 1.245),
               neck=(0.025, 1.455), Head=(0.012, 1.545), crown=(0.020, 1.795)),
    shoulder=((0.045, 0.022, 1.415), (0.150, 0.020, 1.395)),
    elbow=(0.272, 0.010, 1.180),
    wrist=(0.382, None, 0.974),
    fingers=dict(
        Index=((0.4474, 0.909), (0.468, 0.890), (0.4817, 0.8766), (0.5006, 0.8526)),
        Middle=((0.432, 0.897), (0.449, 0.8646), (0.463, 0.847), (0.478, 0.820)),
        Ring=((0.4114, 0.892), (0.4217, 0.863), (0.4286, 0.8406), (0.4389, 0.8114)),
        Little=((0.389, 0.892), (0.389, 0.8646), (0.3898, 0.842), (0.396, 0.821)),
        Thumb=((0.3994, 0.969), (0.437, 0.962), (0.461, 0.950), (0.492, 0.9486)),
    ),
    hip=(0.095, 0.005, 0.900),
    knee=(0.108, 0.005, 0.500),
    ankle=(0.125, 0.055, 0.135),
    ball=(0.126, -0.060, 0.034),
    toe=(0.127, -0.153, 0.034),
    jaw_line=((-0.14, 1.518), (-0.042, 1.520), (-0.010, 1.553), (0.030, 1.545), (0.060, 1.530), (0.15, 1.525)),
    neck_radius=(0.055, 0.075),
    eyes=dict(Left=dict(x=0.0300, z=1.6315, half=0.0139, up=0.0122, down=0.0120, drop=0.0),
              Right=dict(x=-0.0361, z=1.6310, half=0.0148, up=0.0126, down=0.0122, drop=0.0)),
    ball_radius=0.0172, iris=0.0072, iris_colour=(0.42, 0.28, 0.19),
    lid_room=(0.017, 0.012),
    mouth=dict(x=-0.0025, half=0.0270, z=1.5695, corner=0.0020, hinge=(0.0, 1.602), open=10.0, skirt=0.030),
    brow=dict(x=(0.015, 0.053), z=1.662, tall=0.011, cap=(1.676, 0.0)),
    cheek=(0.045, 1.600),
    hems=((1.000, 0.770, 0.240),),
    tris=dict(body=34000, hands=9000, back=10000, face=12000),
)

PEOPLE = dict(bram=BRAM, sarr=SARR, wilf=WILF)
