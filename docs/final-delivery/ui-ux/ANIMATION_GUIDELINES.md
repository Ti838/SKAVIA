# SKAVIA Micro-Animation Guidelines (`lib/shared/motion/`)

- **Sakuga Motion Primitives:** `sakuga_motion.dart`, `sakuga_physics.dart`, `sakuga_pressable.dart`, `sakuga_toast.dart`, `sakuga_checkbox.dart`, `sakuga_radio.dart`, `sakuga_toggle.dart`, `sakuga_tabs.dart`, `sakuga_progress.dart`, `sakuga_rating.dart`, `sakuga_slider.dart`, `sakuga_tooltip.dart`, `sakuga_vfx_overlay.dart`.
- **Rules:** Always obey `SakugaMotion.isReduced(context)` (`MediaQuery.disableAnimations`), keep transitions concise (`160–240ms`), avoid blocking tap targets, and avoid layout-thrashing animations.
