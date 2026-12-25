import { spawnSync } from 'node:child_process';
import { mkdir, mkdtemp, rm, stat, writeFile } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { chromium } from 'playwright';

const scriptDir = path.dirname(fileURLToPath(import.meta.url));
const projectDir = path.resolve(scriptDir, '..');
const htmlPath = path.join(scriptDir, 'how-it-works-demo.html');
const outputDir = path.join(projectDir, 'public', 'videos');
const videoPath = path.join(outputDir, 'skavia-how-it-works.mp4');
const posterPath = path.join(outputDir, 'skavia-how-it-works-poster.jpg');
const captionsPath = path.join(outputDir, 'skavia-how-it-works.vtt');
const frameRate = 24;
const sceneDurations = [5.32, 5.2, 4.16, 4.26, 8.64, 6.42];
const durationSeconds = sceneDurations.reduce((total, seconds) => total + seconds, 0);
const frameCount = frameRate * durationSeconds;
const voiceoverPath = path.join(scriptDir, 'assets', 'skavia-how-it-works-voiceover.mp3');
const voiceoverLines = [
  'Welcome to SKAVIA. This is an illustrative walkthrough of the service workflow.',
  'Choose a catalog service, describe the work, and review your request before sending.',
  'Review profile information and follow assignment status for your booking.',
  // Shown, not spoken: the recorded line here gave wrong advice about the code.
  'Check the finished work first. Then share your completion code. It releases the payment.',
  'Example only. The default split is eighty-five percent specialist, fifteen percent platform, zero broker. Approved rates can differ.',
  'Check the booking, payment, and completion records in SKAVIA.',
];

if (voiceoverLines.length !== sceneDurations.length) {
  throw new Error('Each scene must have one matching narration line.');
}

const captionTimings = [
  [0.16, 5.28],
  [5.36, 10.48],
  [10.56, 14.64],
  [14.72, 18.8],
  [19.08, 27.52],
  [27.64, 31.12],
];

function formatVttTime(seconds) {
  const totalMilliseconds = Math.round(seconds * 1000);
  const hours = Math.floor(totalMilliseconds / 3_600_000);
  const minutes = Math.floor((totalMilliseconds % 3_600_000) / 60_000);
  const wholeSeconds = Math.floor((totalMilliseconds % 60_000) / 1000);
  const milliseconds = totalMilliseconds % 1000;
  return `${String(hours).padStart(2, '0')}:${String(minutes).padStart(2, '0')}:${String(wholeSeconds).padStart(2, '0')}.${String(milliseconds).padStart(3, '0')}`;
}

function runFfmpeg(args, label) {
  const result = spawnSync('ffmpeg', args, { stdio: 'inherit', windowsHide: true });
  if (result.status !== 0) throw new Error(`${label} failed with status ${result.status}.`);
}

const tempDir = await mkdtemp(path.join(os.tmpdir(), 'skavia-product-demo-'));
const framesDir = path.join(tempDir, 'frames');
const silentVideoPath = path.join(tempDir, 'skavia-silent.mp4');
await mkdir(framesDir, { recursive: true });
let browser;

try {
  browser = await chromium.launch({
    channel: 'chrome',
    headless: true,
    args: ['--disable-crash-reporter', '--disable-crashpad'],
  });
  const page = await browser.newPage({
    viewport: { width: 1280, height: 720 },
    deviceScaleFactor: 1,
  });
  await page.goto(pathToFileURL(htmlPath).href, { waitUntil: 'load' });

  for (let frame = 0; frame < frameCount; frame += 1) {
    await page.evaluate((time) => window.renderAt(time), (frame / frameRate) * 1000);
    const framePath = path.join(framesDir, `frame-${String(frame).padStart(5, '0')}.png`);
    await page.screenshot({ path: framePath, type: 'png' });
  }
  await browser.close();
  browser = undefined;
  const voiceoverStat = await stat(voiceoverPath);
  if (voiceoverStat.size < 10_000) throw new Error('The ElevenLabs narration asset is missing or unexpectedly small.');
  const voiceoverProbe = spawnSync(
    'ffprobe',
    ['-v', 'error', '-show_entries', 'format=duration', '-of', 'default=noprint_wrappers=1:nokey=1', voiceoverPath],
    { encoding: 'utf8', windowsHide: true },
  );
  const voiceoverDuration = Number(voiceoverProbe.stdout.trim());
  if (voiceoverProbe.status !== 0 || !Number.isFinite(voiceoverDuration) || voiceoverDuration > durationSeconds) {
    throw new Error('Could not validate the ElevenLabs voiceover duration.');
  }

  await mkdir(outputDir, { recursive: true });
  runFfmpeg(
    [
      '-y',
      '-framerate', String(frameRate),
      '-i', path.join(framesDir, 'frame-%05d.png'),
      '-t', String(durationSeconds),
      '-an',
      '-c:v', 'libx264',
      '-preset', 'slow',
      '-crf', '18',
      '-pix_fmt', 'yuv420p',
      '-movflags', '+faststart',
      silentVideoPath,
    ],
    'Silent video render',
  );

  runFfmpeg(
    [
      '-y', '-i', silentVideoPath, '-i', voiceoverPath,
      '-map', '0:v:0', '-map', '1:a:0',
      '-af', "volume=enable='between(t,14.66,18.96)':volume=0,loudnorm=I=-16:TP=-1.5:LRA=11,apad",
      '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k',
      '-ar', '48000',
      '-t', String(durationSeconds), '-movflags', '+faststart', videoPath,
    ],
    'Narrated MP4 mux',
  );

  runFfmpeg(
    ['-y', '-ss', '00:00:02', '-i', videoPath, '-frames:v', '1', '-q:v', '2', '-update', '1', posterPath],
    'Poster extraction',
  );

  await writeFile(
    captionsPath,
    `WEBVTT\n\n${voiceoverLines.map((line, index) => `${formatVttTime(captionTimings[index][0])} --> ${formatVttTime(captionTimings[index][1])}\n${line}`).join('\n\n')}\n`,
    'utf8',
  );

  const videoStat = await stat(videoPath);
  console.log(`Created ${videoPath}`);
  console.log(`MP4 size: ${(videoStat.size / 1024 / 1024).toFixed(2)} MB`);
  console.log(`Duration: ${durationSeconds}s · ${frameRate} fps · voiceover: English (ElevenLabs v4 · Huda)`);
} finally {
  await browser?.close().catch(() => {});
  const tempRoot = path.resolve(os.tmpdir());
  const resolvedTempDir = path.resolve(tempDir);
  if (resolvedTempDir.startsWith(tempRoot + path.sep)) {
    await rm(resolvedTempDir, { recursive: true, force: true });
  }
}
