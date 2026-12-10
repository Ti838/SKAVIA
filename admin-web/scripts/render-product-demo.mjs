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
const sceneDurations = [5, 6, 6, 6, 12, 5];
const durationSeconds = sceneDurations.reduce((total, seconds) => total + seconds, 0);
const frameCount = frameRate * durationSeconds;
const voiceoverLines = [
  'Welcome to SKAVIA, the accountable platform for skilled services.',
  'Choose a service, describe the work, and review your request before sending.',
  'Review a specialist profile and follow availability through the dispatch handoff.',
  'At arrival, both sides confirm the visit with a private four-digit code.',
  'Verified records show settlement. This sample payment of two thousand five hundred taka gives the specialist eighty-five percent, SKAVIA fifteen percent, and brokers zero.',
  'Every service step stays clear and traceable with SKAVIA.',
];

if (voiceoverLines.length !== sceneDurations.length) {
  throw new Error('Each scene must have one matching narration line.');
}

function runFfmpeg(args, label) {
  const result = spawnSync('ffmpeg', args, { stdio: 'inherit', windowsHide: true });
  if (result.status !== 0) throw new Error(`${label} failed with status ${result.status}.`);
}

const tempDir = await mkdtemp(path.join(os.tmpdir(), 'skavia-product-demo-'));
const framesDir = path.join(tempDir, 'frames');
const silentVideoPath = path.join(tempDir, 'skavia-silent.mp4');
const narrationPaths = voiceoverLines.map((_, index) =>
  path.join(tempDir, `voiceover-${index + 1}.wav`),
);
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

  for (let index = 0; index < voiceoverLines.length; index += 1) {
    const line = voiceoverLines[index];
    if (/[':]/.test(line)) throw new Error('Narration text must not contain filter delimiters.');
    runFfmpeg(
      [
        '-hide_banner', '-loglevel', 'error', '-y',
        '-f', 'lavfi', '-i', `flite=text='${line}':voice=slt`,
        '-ar', '48000', '-ac', '2', '-c:a', 'pcm_s16le', narrationPaths[index],
      ],
      `Narration scene ${index + 1}`,
    );
    const probe = spawnSync(
      'ffprobe',
      ['-v', 'error', '-show_entries', 'format=duration', '-of', 'default=noprint_wrappers=1:nokey=1', narrationPaths[index]],
      { encoding: 'utf8', windowsHide: true },
    );
    const spokenDuration = Number(probe.stdout.trim());
    if (probe.status !== 0 || !Number.isFinite(spokenDuration)) {
      throw new Error(`Could not inspect voiceover scene ${index + 1}.`);
    }
    if (spokenDuration > sceneDurations[index] - 0.15) {
      throw new Error(`Voiceover scene ${index + 1} runs too long (${spokenDuration.toFixed(2)}s).`);
    }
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
      '-preset', 'medium',
      '-crf', '19',
      '-pix_fmt', 'yuv420p',
      '-movflags', '+faststart',
      silentVideoPath,
    ],
    'Silent video render',
  );

  const audioInputs = narrationPaths.flatMap((audioPath) => ['-i', audioPath]);
  const segmentFilters = sceneDurations.map((seconds, index) =>
    `[${index + 1}:a]apad=whole_dur=${seconds},atrim=duration=${seconds},asetpts=PTS-STARTPTS[scene${index}]`,
  );
  const concatInputs = sceneDurations.map((_, index) => `[scene${index}]`).join('');
  const audioFilter = `${segmentFilters.join(';')};${concatInputs}concat=n=${sceneDurations.length}:v=0:a=1, loudnorm=I=-16:TP=-1.5:LRA=11[voice]`;
  runFfmpeg(
    [
      '-y', '-i', silentVideoPath, ...audioInputs,
      '-filter_complex', audioFilter,
      '-map', '0:v:0', '-map', '[voice]',
      '-c:v', 'copy', '-c:a', 'aac', '-b:a', '128k',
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
    `WEBVTT\n\n00:00:00.000 --> 00:00:05.000\n${voiceoverLines[0]}\n\n00:00:05.000 --> 00:00:11.000\n${voiceoverLines[1]}\n\n00:00:11.000 --> 00:00:17.000\n${voiceoverLines[2]}\n\n00:00:17.000 --> 00:00:23.000\n${voiceoverLines[3]}\n\n00:00:23.000 --> 00:00:35.000\n${voiceoverLines[4]}\n\n00:00:35.000 --> 00:00:40.000\n${voiceoverLines[5]}\n`,
    'utf8',
  );

  const videoStat = await stat(videoPath);
  console.log(`Created ${videoPath}`);
  console.log(`MP4 size: ${(videoStat.size / 1024 / 1024).toFixed(2)} MB`);
  console.log(`Duration: ${durationSeconds}s · ${frameRate} fps · voiceover: English (Flite SLT)`);
} finally {
  await browser?.close().catch(() => {});
  const tempRoot = path.resolve(os.tmpdir());
  const resolvedTempDir = path.resolve(tempDir);
  if (resolvedTempDir.startsWith(tempRoot + path.sep)) {
    await rm(resolvedTempDir, { recursive: true, force: true });
  }
}
