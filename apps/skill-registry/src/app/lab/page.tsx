import type { Metadata } from "next";
import { LabView } from "@/features/lab/lab-view";

export const metadata: Metadata = { title: "The Dev Loop — Lab runbook" };

export default function LabPage() {
  return <LabView />;
}
