import { Component, OnDestroy, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RouterOutlet } from '@angular/router';
import { LocalPdfRecord, LocalPdfStorageService } from './services/local-pdf-storage';

@Component({
  selector: 'app-root',
  standalone: true,
  imports: [CommonModule, RouterOutlet],
  templateUrl: './app.html',
  styleUrl: './app.css'
})
export class AppComponent implements OnInit, OnDestroy {
  rpgRole: 'master' | 'player' = 'player';
  campaignName = 'Campanha';
  gameSystem = 'Sistema da campanha';
  savedPdfs: LocalPdfRecord[] = [];
  localPdfsOpen = false;
  private readonly localPdfStorage = inject(LocalPdfStorageService);
  private removeMessageListener?: () => void;
  private editor?: { loadPdfFile: (file: File) => Promise<void> };
  private pendingPdf?: File;

  async ngOnInit() {
    if (typeof window === 'undefined') return;
    const params = new URLSearchParams(window.location.search);
    const roleFromUrl = params.get('rpgRole');
    if (roleFromUrl === 'master' || roleFromUrl === 'player') {
      localStorage.setItem('pdfmaster_rpg_role', roleFromUrl);
    }
    const campaignId = params.get('campaignId');
    if (campaignId) localStorage.setItem('pdfmaster_rpg_campaign', campaignId);
    const campaignName = params.get('campaignName');
    if (campaignName) localStorage.setItem('pdfmaster_rpg_campaign_name', campaignName);
    const gameSystem = params.get('gameSystem');
    if (gameSystem) localStorage.setItem('pdfmaster_rpg_system', gameSystem);
    const participantId = params.get('participantId');
    if (participantId) localStorage.setItem('pdfmaster_rpg_participant', participantId);
    this.rpgRole = localStorage.getItem('pdfmaster_rpg_role') === 'master' ? 'master' : 'player';
    this.campaignName = localStorage.getItem('pdfmaster_rpg_campaign_name') ?? 'Campanha';
    this.gameSystem = localStorage.getItem('pdfmaster_rpg_system') ?? 'Sistema da campanha';
    const listener = (event: MessageEvent) => {
      if (event.origin !== window.location.origin || !event.data || event.data.type !== 'rpg-open-pdf') return;
      const { fileName, base64 } = event.data as { fileName?: unknown; base64?: unknown };
      if (typeof fileName !== 'string' || typeof base64 !== 'string' || base64.length > 36_000_000) return;
      try {
        const binary = atob(base64);
        const bytes = Uint8Array.from(binary, (character) => character.charCodeAt(0));
        const file = new File([bytes], fileName, { type: 'application/pdf' });
        if (this.editor) void this.editor.loadPdfFile(file);
        else this.pendingPdf = file;
      } catch {
        // Ignore malformed messages from the host page.
      }
    };
    window.addEventListener('message', listener);
    this.removeMessageListener = () => window.removeEventListener('message', listener);
    if (window.parent !== window) {
      window.parent.postMessage({type: 'rpg-pdf-editor-ready'}, window.location.origin);
    }
    await this.reloadLocalPdfs();
  }

  onRouteActivated(component: unknown): void {
    const editor = component as { loadPdfFile?: (file: File) => Promise<void> };
    this.editor = typeof editor.loadPdfFile === 'function'
      ? { loadPdfFile: (file) => editor.loadPdfFile!(file) }
      : undefined;
    if (this.pendingPdf && this.editor) {
      const file = this.pendingPdf;
      this.pendingPdf = undefined;
      void this.editor.loadPdfFile(file);
    }
  }

  onRouteDeactivated(): void {
    this.editor = undefined;
  }

  async toggleLocalPdfs(): Promise<void> {
    this.localPdfsOpen = !this.localPdfsOpen;
    if (this.localPdfsOpen) await this.reloadLocalPdfs();
  }

  async reloadLocalPdfs(): Promise<void> {
    if (typeof indexedDB === 'undefined') {
      this.savedPdfs = [];
      return;
    }
    try {
      this.savedPdfs = await this.localPdfStorage.listPdfs();
    } catch {
      this.savedPdfs = [];
    }
  }

  openSavedPdf(record: LocalPdfRecord): void {
    const file = new File([record.blob], record.name, {type: 'application/pdf'});
    if (this.editor) void this.editor.loadPdfFile(file);
    else this.pendingPdf = file;
    this.localPdfsOpen = false;
  }

  downloadSavedPdf(record: LocalPdfRecord): void {
    const url = URL.createObjectURL(record.blob);
    const anchor = document.createElement('a');
    anchor.href = url;
    anchor.download = record.name;
    anchor.click();
    URL.revokeObjectURL(url);
  }

  async deleteSavedPdf(record: LocalPdfRecord): Promise<void> {
    await this.localPdfStorage.deletePdf(record.id);
    this.savedPdfs = this.savedPdfs.filter((item) => item.id !== record.id);
  }

  ngOnDestroy(): void {
    this.removeMessageListener?.();
  }
}
