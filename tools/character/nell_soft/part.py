"""Builds soft Nell's head into a .blend of its own. Her hair and body are ../nell's:

    blender -b --factory-startup -P part.py -- FOLDER"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "nell")]
import bpy

folder = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.preferences.addon_enable(module="cycles")
import head

head.build()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, "head.blend"), compress=False)
