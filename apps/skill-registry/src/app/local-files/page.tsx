import type { Metadata } from "next";
import { LocalFilesView } from "@/features/local-files/local-files-view";

export const metadata: Metadata = { title: "The Dev Loop — Local files" };

export default function LocalFilesPage() {
  return <LocalFilesView />;
}
