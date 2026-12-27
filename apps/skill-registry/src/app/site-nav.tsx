// App chrome: shared site nav with active-link state.
"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";

const LINKS = [
  { href: "/", label: "Overview" },
  { href: "/architect", label: "Architect" },
  { href: "/planner", label: "Planner" },
  { href: "/orch", label: "Orch" },
  { href: "/skills", label: "Skills" },
  { href: "/setup", label: "Setup" },
  { href: "/evaluation", label: "Evaluation" },
  { href: "/night-shift", label: "Night shift" },
  { href: "/differences", label: "Desktop differences" },
  { href: "/local-files", label: "Local files" },
];

export function SiteNav() {
  const pathname = usePathname();
  const isOn = (href: string) =>
    href === "/" ? pathname === "/" : pathname.startsWith(href);

  return (
    <header className="sitenav-bar">
      <nav className="sitenav">
        <Link className="brand" href="/">
          Dev Loop
        </Link>
        <span className="nlinks">
          {LINKS.map((l) => (
            <Link
              key={l.href}
              href={l.href}
              className={isOn(l.href) ? "on" : ""}
            >
              {l.label}
            </Link>
          ))}
        </span>
      </nav>
    </header>
  );
}
