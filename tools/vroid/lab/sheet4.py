import sys
from PIL import Image
d, name, out = sys.argv[1:4]
ref = sys.argv[4] if len(sys.argv) > 4 else 'kid_boy'
def crop(n, box, size):
    im = Image.open(d + '/' + n + '.png'); w, h = im.size
    return im.crop((w//2-box[0], h//2-box[1], w//2+box[0], h//2+box[1])).resize(size)
sheet = Image.new('RGB', (2400, 1576))
for i, n in enumerate([ref+'_play_front_neutral', name+'_play_front_neutral', name+'_move_Walk_20', name+'_move_Walk_60']):
    sheet.paste(crop(n, (150, 225), (600, 900)), (i*600, 0))
for i, n in enumerate([ref+'_close_front_neutral', name+'_close_front_neutral', name+'_close_angle_joy', name+'_join_behind']):
    sheet.paste(Image.open(d+'/'+n+'.png').resize((600, 338)), (i*600, 900))
for i, n in enumerate([ref+'_close_angle_neutral', name+'_close_angle_neutral', name+'_join_profile', name+'_turn_angle']):
    sheet.paste(Image.open(d+'/'+n+'.png').resize((600, 338)), (i*600, 1238))
sheet.save(out)
