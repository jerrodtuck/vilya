"use client";

import { useEffect } from "react";

/**
 * Publishes the measured site navigation height as `--sitenav-h`, so a second
 * sticky bar sits directly under it. The navigation has one or two rows,
 * depending on the width and the link count (#469).
 */
export function useSiteNavHeight() {
  useEffect(() => {
    const nav = document.querySelector<HTMLElement>(".sitenav-bar");
    if (!nav || typeof ResizeObserver === "undefined") return;
    const root = document.documentElement;
    const observer = new ResizeObserver(() => {
      // Round down: a sub-pixel overlap is invisible, a sub-pixel gap is not.
      root.style.setProperty("--sitenav-h", `${Math.floor(nav.getBoundingClientRect().height)}px`);
    });
    observer.observe(nav);
    return () => {
      observer.disconnect();
      root.style.removeProperty("--sitenav-h");
    };
  }, []);
}
