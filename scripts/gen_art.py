#!/usr/bin/env python3
"""Game artwork from Hugging Face image generation: the FALLBACK when Figma art is not available
(owner, 2026-12-16). Figma art comes first.

Usage:
  gen_art.py --out DIR --name robot_happy --prompt "a toy robot head, smiling" [--n 3] [--size 512]

- Calls the Hugging Face router (fal-ai FLUX.1 schnell) and saves DIR/<name>_<i>.jpg.
- The API key is NEVER in code or in the repo: the session's proxy adds it. If you run this
  somewhere the proxy does not, set HF_TOKEN in the environment (never commit it).
- A fixed style prefix and a ban on people and animals are added to every prompt (owner rule
  "no living beings", 2026-11-22). Look at every image before you use it; reject any that show a
  person, an animal, a face of a living being, text or a logo.
- Every image you keep must get a row in the game's assets/LICENSES.md:
  `| path | AI-generated (FLUX.1 schnell via Hugging Face, prompt in assets/art-prompts.md) | project-owned | own-made, ya-spark |`
  and its prompt goes in assets/art-prompts.md (this script appends it when --log is given).
"""
import argparse, json, os, sys, urllib.request

URL = 'https://router.huggingface.co/fal-ai/fal-ai/flux/schnell'
STYLE = ('flat vector illustration, rounded simple shapes, no outlines, no gradients, soft darker shade for depth, '
         'one small yellow accent, plain solid background, game asset, ')
BAN = ', no people, no humans, no faces of people, no animals, no text, no letters, no logo, no watermark'


def call(prompt, size):
    body = json.dumps({'prompt': STYLE + prompt + BAN, 'image_size': {'width': size, 'height': size},
                       'num_inference_steps': 4}).encode()
    req = urllib.request.Request(URL, body, {'Content-Type': 'application/json',
                                             'Authorization': 'Bearer ' + os.environ.get('HF_TOKEN', 'proxy')})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.load(r)['images'][0]['url']


def main():
    a = argparse.ArgumentParser()
    a.add_argument('--out', required=True)
    a.add_argument('--name', required=True)
    a.add_argument('--prompt', required=True)
    a.add_argument('--n', type=int, default=1)
    a.add_argument('--size', type=int, default=512)
    a.add_argument('--log', help='append the prompt to this art-prompts.md')
    o = a.parse_args()
    os.makedirs(o.out, exist_ok=True)
    for i in range(o.n):
        url = call(o.prompt, o.size)
        path = os.path.join(o.out, f'{o.name}_{i + 1}.jpg')
        with urllib.request.urlopen(url, timeout=60) as r, open(path, 'wb') as f:
            f.write(r.read())
        print(path)
    if o.log:
        with open(o.log, 'a') as f:
            f.write(f'- {o.name}: {o.prompt}\n')


if __name__ == '__main__':
    sys.exit(main())
