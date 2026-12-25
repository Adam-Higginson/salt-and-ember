"""Blender's own encoder, for `motion.py video`: a folder of numbered pictures to an MP4 any phone plays.

    blender -b --factory-startup --python tools/anim/encode_video.py -- FOLDER OUT.mp4 FPS
"""
import os
import sys

import bpy

folder, out, fps = sys.argv[sys.argv.index("--") + 1:][:3]
names = sorted(n for n in os.listdir(folder) if n.endswith(".png"))
scene = bpy.context.scene
strips = scene.sequence_editor_create().sequences
strip = strips.new_image("film", os.path.join(folder, names[0]), 1, 1)
for name in names[1:]:
    strip.elements.append(name)
strip.frame_final_duration = len(names)
size = bpy.data.images.load(os.path.join(folder, names[0])).size
scene.render.resolution_x, scene.render.resolution_y = size
scene.render.resolution_percentage = 100
scene.render.fps = int(fps)
scene.frame_start, scene.frame_end = 1, len(names)
# The pictures are finished: no film look on top.
scene.view_settings.view_transform = "Standard"
scene.sequencer_colorspace_settings.name = "sRGB"
scene.render.image_settings.file_format = "FFMPEG"
scene.render.ffmpeg.format = "MPEG4"
scene.render.ffmpeg.codec = "H264"
scene.render.ffmpeg.constant_rate_factor = "HIGH"
scene.render.ffmpeg.audio_codec = "NONE"
scene.render.use_file_extension = False
scene.render.filepath = out
bpy.ops.render.render(animation=True)
