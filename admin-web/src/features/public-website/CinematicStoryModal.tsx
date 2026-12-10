'use client';

import { useEffect, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import Image from 'next/image';
import { Download, Maximize2, Minimize2, Play, Volume2, VolumeX, X } from 'lucide-react';
import { SakugaLink } from '@/components/sakuga';

export function CinematicStoryModal({
  isOpen,
  onClose,
  apkUrl = '/download',
}: {
  isOpen: boolean;
  onClose: () => void;
  apkUrl?: string;
}) {
  const [mounted, setMounted] = useState(false);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [isMuted, setIsMuted] = useState(false);
  const [hasStarted, setHasStarted] = useState(false);
  const playerRef = useRef<HTMLDivElement>(null);
  const videoRef = useRef<HTMLVideoElement>(null);

  useEffect(() => setMounted(true), []);

  useEffect(() => {
    if (!isOpen) return;

    const originalOverflow = document.body.style.overflow;
    const video = videoRef.current;
    document.body.style.overflow = 'hidden';
    if (video) {
      video.pause();
      video.currentTime = 0;
      video.muted = false;
    }
    setIsMuted(false);
    setHasStarted(false);

    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    const handleFullscreenChange = () => {
      setIsFullscreen(document.fullscreenElement === playerRef.current);
    };

    window.addEventListener('keydown', handleKeyDown);
    document.addEventListener('fullscreenchange', handleFullscreenChange);
    return () => {
      document.body.style.overflow = originalOverflow;
      window.removeEventListener('keydown', handleKeyDown);
      document.removeEventListener('fullscreenchange', handleFullscreenChange);
      video?.pause();
    };
  }, [isOpen, onClose]);

  if (!isOpen || !mounted) return null;

  const handleToggleFullscreen = async () => {
    const player = playerRef.current;
    if (!player) return;

    try {
      if (document.fullscreenElement === player) {
        await document.exitFullscreen();
      } else {
        await player.requestFullscreen();
      }
    } catch {
      // Native video controls still provide fullscreen where supported.
    }
  };

  const handleToggleMute = () => {
    const video = videoRef.current;
    if (!video) return;
    video.muted = !video.muted;
    setIsMuted(video.muted);
  };

  const handlePlayWithNarration = async () => {
    const video = videoRef.current;
    if (!video) return;
    video.muted = false;
    setIsMuted(false);
    try {
      await video.play();
      setHasStarted(true);
    } catch {
      setHasStarted(false);
    }
  };

  const handleBackdropClick = (event: React.MouseEvent<HTMLDivElement>) => {
    if (event.target === event.currentTarget) onClose();
  };

  return createPortal(
    <div
      role="dialog"
      aria-modal="true"
      aria-label="How SKAVIA Works product video"
      onClick={handleBackdropClick}
      className="fixed inset-0 z-[99999] grid place-items-center overflow-hidden bg-black/85 p-2 backdrop-blur-2xl animate-fade-in sm:p-6"
    >
      <div
        ref={playerRef}
        className="skavia-story-modal relative flex h-[92dvh] w-full max-w-6xl flex-col overflow-hidden rounded-2xl border shadow-2xl sm:rounded-3xl"
        style={{
          borderColor: 'var(--border-subtle)',
          backgroundColor: 'var(--bg-surface)',
          color: 'var(--text-primary)',
        }}
      >
        <header
          className="flex shrink-0 items-center justify-between gap-4 border-b px-4 py-3 sm:px-6 sm:py-4"
          style={{ borderColor: 'var(--border-subtle)' }}
        >
          <div className="flex min-w-0 items-center gap-3">
            <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-[var(--brand-primary)] p-1.5 shadow-sm">
              <Image
                src="/images/skavia-logo.png"
                alt="SKAVIA logo"
                width={36}
                height={36}
                className="h-full w-full object-contain"
              />
            </div>
            <div className="min-w-0">
              <p className="truncate text-sm font-extrabold tracking-tight text-[var(--brand-primary)]">
                SKAVIA PRODUCT WALKTHROUGH
              </p>
              <p className="text-[11px] text-[var(--text-muted)]">
                6 scenes · 40 seconds · English narration · optional captions
              </p>
            </div>
          </div>

          <div className="flex shrink-0 items-center gap-2">
            <button
              type="button"
              onClick={handleToggleMute}
              aria-label={isMuted ? 'Turn narration sound on' : 'Mute narration'}
              aria-pressed={!isMuted}
              title={isMuted ? 'Turn sound on' : 'Mute sound'}
              className="rounded-lg border p-2 transition hover:bg-slate-100 dark:hover:bg-slate-800"
              style={{ borderColor: 'var(--border-subtle)' }}
            >
              {isMuted ? <VolumeX className="h-4 w-4" /> : <Volume2 className="h-4 w-4" />}
            </button>
            <button
              type="button"
              onClick={handleToggleFullscreen}
              aria-label={isFullscreen ? 'Exit fullscreen' : 'Enter fullscreen'}
              title={isFullscreen ? 'Exit fullscreen' : 'Fullscreen'}
              className="rounded-lg border p-2 transition hover:bg-slate-100 dark:hover:bg-slate-800"
              style={{ borderColor: 'var(--border-subtle)' }}
            >
              {isFullscreen ? <Minimize2 className="h-4 w-4" /> : <Maximize2 className="h-4 w-4" />}
            </button>
            <button
              type="button"
              onClick={onClose}
              aria-label="Close product video"
              className="rounded-lg border p-2 transition hover:bg-slate-100 dark:hover:bg-slate-800"
              style={{ borderColor: 'var(--border-subtle)' }}
            >
              <X className="h-4 w-4" />
            </button>
          </div>
        </header>

        <div className="skavia-story-video-area relative flex min-h-0 flex-1 items-center justify-center overflow-hidden p-2 sm:p-4">
          <video
            ref={videoRef}
            muted={isMuted}
            playsInline
            controls
            preload="metadata"
            poster="/videos/skavia-how-it-works-poster.jpg"
            onVolumeChange={() => setIsMuted(Boolean(videoRef.current?.muted))}
            onPlay={() => setHasStarted(true)}
            onEnded={() => setHasStarted(false)}
            className="skavia-story-video h-full w-full rounded-xl bg-[#070a11] object-contain shadow-lg sm:rounded-2xl"
          >
            <source src="/videos/skavia-how-it-works.mp4" type="video/mp4" />
            <track
              kind="captions"
              src="/videos/skavia-how-it-works.vtt"
              srcLang="en"
              label="English"
            />
            Your browser does not support embedded video.
          </video>
          {!hasStarted && (
            <button
              type="button"
              onClick={() => void handlePlayWithNarration()}
              aria-label="Play SKAVIA walkthrough with narration"
              className="absolute left-1/2 top-1/2 inline-flex -translate-x-1/2 -translate-y-1/2 items-center gap-2 rounded-full border border-white/25 bg-slate-950/80 px-5 py-3 text-sm font-semibold text-white shadow-xl backdrop-blur transition hover:bg-slate-900 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-white"
            >
              <Play className="h-4 w-4 fill-current" />
              <span>Play with narration</span>
            </button>
          )}
          <p className="pointer-events-none absolute bottom-5 left-1/2 -translate-x-1/2 rounded-full bg-black/60 px-3 py-1 text-[10px] text-white/90 shadow-lg">
            Illustrative demo UI and figures · synthetic narration · optional English captions
          </p>
        </div>

        <footer
          className="flex shrink-0 flex-wrap items-center justify-between gap-3 border-t px-4 py-3 sm:px-6 sm:py-4"
          style={{
            borderColor: 'var(--border-subtle)',
            backgroundColor: 'var(--bg-surface)',
          }}
        >
          <span className="text-xs text-[var(--text-muted)]">
            Request · dispatch · arrival · settlement
          </span>
          <SakugaLink
            href={apkUrl}
            onClick={onClose}
            className="inline-flex items-center gap-2 rounded-xl bg-[var(--brand-primary)] px-4 py-2.5 text-xs font-bold text-[var(--on-brand-primary)] shadow-md transition hover:brightness-110"
          >
            <Download className="h-3.5 w-3.5" />
            <span>Explore SKAVIA</span>
          </SakugaLink>
        </footer>
      </div>
    </div>,
    document.body,
  );
}
