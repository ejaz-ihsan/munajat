#!/bin/bash
# Munajat · makes the Safar word and dua audio with Google Cloud Text-to-Speech.
# Run it in Google Cloud Shell (console.cloud.google.com, project munajat-a80b4):
#   curl -sL https://ejaz-ihsan.github.io/munajat/audio/make.sh | bash
# Only some files:  curl -sL https://ejaz-ihsan.github.io/munajat/audio/make.sh | ONLY=d01_0 bash
# Only the new Safar words:  curl -sL https://ejaz-ihsan.github.io/munajat/audio/make.sh | ONLY=@new-words bash
# It uses your own Cloud Shell login. No key or password is stored anywhere.
set -e
PROJECT="munajat-a80b4"
VOICE="${VOICE:-ar-XA-Wavenet-B}"   # male Arabic voice. Try ar-XA-Wavenet-C for another male voice.

echo "1/4  Using project $PROJECT"
gcloud config set project "$PROJECT" >/dev/null

echo "2/4  Turning on the Text-to-Speech API (once)"
gcloud services enable texttospeech.googleapis.com

echo "3/4  Making the audio files"
rm -rf ~/munajat-audio && mkdir -p ~/munajat-audio && cd ~/munajat-audio
curl -sL "https://ejaz-ihsan.github.io/munajat/audio/list.json?t=$(date +%s)" -o list.json
case "${ONLY:-}" in @*) curl -sL "https://ejaz-ihsan.github.io/munajat/audio/${ONLY#@}.json?t=$(date +%s)" -o only.json ;; esac
VOICE="$VOICE" PROJECT="$PROJECT" ONLY="${ONLY:-}" python3 - <<'PY'
import json, os, base64, subprocess, urllib.request, urllib.error, time
tok = subprocess.check_output(["gcloud", "auth", "print-access-token"]).decode().strip()
items = json.load(open("list.json"))
only = os.environ.get("ONLY", "")
only = json.load(open("only.json")) if only.startswith("@") else [x for x in only.split(",") if x]
if only: items = [it for it in items if it["id"] in only]
done = 0
for it in items:
    body = {"input": {"text": it["text"]},
            "voice": {"languageCode": "ar-XA", "name": os.environ["VOICE"]},
            "audioConfig": {"audioEncoding": "MP3", "speakingRate": it.get("rate", 0.85)}}
    req = urllib.request.Request("https://texttospeech.googleapis.com/v1/text:synthesize",
        data=json.dumps(body).encode(),
        headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json",
                 "x-goog-user-project": os.environ["PROJECT"]})
    for attempt in range(3):
        try:
            r = json.load(urllib.request.urlopen(req)); break
        except urllib.error.HTTPError as e:
            msg = e.read().decode()[:300]
            if attempt == 2: raise SystemExit("Stopped at " + it["id"] + ": " + msg)
            time.sleep(2)
    open(it["id"] + ".mp3", "wb").write(base64.b64decode(r["audioContent"]))
    done += 1
    print(f"  {done}/{len(items)}  {it['id']}  {it['label']}")
PY

echo "4/4  Packing"
rm -f ~/munajat-audio.zip && zip -q ~/munajat-audio.zip *.mp3
echo ""
echo "Done: $(ls *.mp3 | wc -l) files in ~/munajat-audio.zip"
echo "Download it: Cloud Shell menu (⋮) > Download > type  munajat-audio.zip"
