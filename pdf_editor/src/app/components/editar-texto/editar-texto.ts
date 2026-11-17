import { AfterViewInit, Component, OnDestroy, ViewChild, ViewChildren, ElementRef, QueryList, ChangeDetectorRef, HostListener, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import * as pdfjsLib from 'pdfjs-dist';
import { PDFDocument, rgb, StandardFonts } from 'pdf-lib';
import { LocalPdfStorageService } from '../../services/local-pdf-storage';

interface SpanItem {
  id: string;
  text: string;
  textoOriginal: string;
  x: number;
  y: number;
  w: number;
  h: number;
  bbox: [number, number, number, number];
  modificado: boolean;
  fontFamily: string;
  fontSize: number;
  bold: boolean;
  italic: boolean;
  underline: boolean;
  strikeThrough: boolean;
  color: string;
  destacado?: boolean;
  fundo?: string;
  corDestaque?: string;
  textAlign: 'left' | 'center' | 'right';
  verticalAlign: 'top' | 'middle' | 'bottom';
  novo?: boolean;
}

interface ImagemItem {
  id: string;
  dataUrl: string;
  x: number;
  y: number;
  w: number;
  h: number;
  bbox: [number, number, number, number];
  novo: boolean;
}

interface TracoCaneta {
  pontos: Array<{ x: number; y: number }>;
  cor: string;
  largura: number;
  opacidade: number;
}

interface PaginaEmBranco {
  width: number;
  height: number;
}

type HandlePosition = 'nw' | 'n' | 'ne' | 'e' | 'se' | 's' | 'sw' | 'w';

@Component({
  selector: 'app-editar-texto',
  standalone: true,
  imports: [CommonModule, FormsModule],
  templateUrl: './editar-texto.html',
  styleUrl: './editar-texto.css'
})
export class EditarTextoComponent implements AfterViewInit, OnDestroy {
  @ViewChild('pdfCanvas') canvasRef!: ElementRef<HTMLCanvasElement>;
  @ViewChild('canvasArea') canvasAreaRef!: ElementRef<HTMLDivElement>;
  @ViewChildren('thumbnailCanvas') thumbnailCanvases!: QueryList<ElementRef<HTMLCanvasElement>>;

  arquivoSelecionado: File | null = null;
  gameSystem = typeof localStorage === 'undefined'
    ? 'Sistema da campanha'
    : localStorage.getItem('pdfmaster_rpg_system') ?? 'Sistema da campanha';
  mostrarFluxoEntrega = true;
  pdfCarregado: boolean = false;
  mostrarEstadoVazio: boolean = true;
  paginaAtual: number = 1;
  totalPaginas: number = 0;
  pdfDoc: any = null;
  escala = 1;

  spansDaPagina: SpanItem[] = [];
  private spansPorPagina = new Map<number, SpanItem[]>();
  imagensDaPagina: ImagemItem[] = [];
  private imagensPorPagina = new Map<number, ImagemItem[]>();
  private tracosPorPagina = new Map<number, TracoCaneta[]>();
  private paginasEmBranco = new Map<number, PaginaEmBranco>();
  spanAtivoId: string | null = null;
  imagemAtivaId: string | null = null;
  manterProporcaoImagem = true;
  manterProporcaoTexto = false;
  modoAdicionarTexto = false;
  modoAdicionarImagem = false;
  modoCaneta = false;
  modoMarcaTexto = false;
  modoBorracha = false;
  imagemPendente: string | null = null;
  miniaturasAbertas = true;
  corCaneta = '#d32f2f';
  corMarcaTexto = '#ffe45c';
  larguraCaneta = 3;
  tracosDaPagina: TracoCaneta[] = [];
  exportandoPdf = false;
  entregandoPdf = false;
  statusEntrega = '';
  mensagemExportacao = 'Preparando seu PDF...';

  private cdr = inject(ChangeDetectorRef);
  private localPdfStorage = inject(LocalPdfStorageService);
  private sequenciaId = 0;
  private resizeState: {
    span: SpanItem;
    handle: HandlePosition;
    startX: number;
    startY: number;
    startWidth: number;
    startHeight: number;
    startLeft: number;
    startTop: number;
  } | null = null;
  private imageResizeState: {
    imagem: ImagemItem;
    handle: HandlePosition;
    startX: number;
    startY: number;
    startWidth: number;
    startHeight: number;
    startLeft: number;
    startTop: number;
  } | null = null;
  private imageDragState: {
    imagem: ImagemItem;
    startX: number;
    startY: number;
    startLeft: number;
    startTop: number;
  } | null = null;
  private tracoEmAndamento: TracoCaneta | null = null;
  private zoomAutomatico = true;
  private resizeObserver?: ResizeObserver;
  private ultimoTamanhoArea = '';
  private reajusteEmAndamento = false;
  private respostaEntregaPendente?: {
    concluir: () => void;
    falhar: (motivo: string) => void;
    timeout: number;
  };

  ngAfterViewInit(): void {
    if (typeof ResizeObserver === 'undefined' || !this.canvasAreaRef) return;
    this.resizeObserver = new ResizeObserver(([entry]) => {
      const largura = Math.round(entry.contentRect.width);
      const altura = Math.round(entry.contentRect.height);
      const chave = `${largura}x${altura}`;
      if (!largura || !altura || chave === this.ultimoTamanhoArea) return;
      this.ultimoTamanhoArea = chave;
      void this.reajustarZoomAutomatico();
    });
    this.resizeObserver.observe(this.canvasAreaRef.nativeElement);
  }

  ngOnDestroy(): void {
    this.resizeObserver?.disconnect();
  }

  readonly fontesDisponiveis = [
    'Arial',
    'Comic Sans MS',
    'Calibri',
    'Cambria',
    'Times New Roman',
    'Courier New',
    'Georgia',
    'Roboto',
    'Open Sans',
    'Tahoma',
    'Trebuchet MS',
    'Verdana',
    'Helvetica',
    'Arial Black',
    'Impact',
  ];
  readonly tamanhosDisponiveis = [8, 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 32, 36, 48];
  readonly coresDisponiveis = [
    { nome: 'Preto', valor: '#000000' },
    { nome: 'Cinza', valor: '#555555' },
    { nome: 'Vermelho', valor: '#d32f2f' },
    { nome: 'Azul', valor: '#1565c0' },
    { nome: 'Verde', valor: '#2e7d32' },
  ];
  readonly coresMarcaTexto = [
    { nome: 'Amarelo', valor: '#ffe45c' },
    { nome: 'Verde', valor: '#8ee6a8' },
    { nome: 'Azul', valor: '#8fd3ff' },
    { nome: 'Rosa', valor: '#ff9ec4' },
    { nome: 'Laranja', valor: '#ffb86b' },
  ];
  get zoomPercent(): number {
    return Math.round(this.escala * 100);
  }

  get pdfDisponivel(): boolean {
    return this.pdfCarregado && this.pdfDoc !== null;
  }

  get isMestre(): boolean {
    return typeof localStorage !== 'undefined' && localStorage.getItem('pdfmaster_rpg_role') === 'master';
  }

  get spanAtivo(): SpanItem | undefined {
    return this.spansDaPagina.find((s) => s.id === this.spanAtivoId);
  }

  get imagemAtiva(): ImagemItem | undefined {
    return this.imagensDaPagina.find((imagem) => imagem.id === this.imagemAtivaId);
  }

  get spansModificadosCount(): number {
    let count = 0;
    this.spansPorPagina.forEach((spans) => {
      count += spans.filter((s) => s.modificado).length;
    });
    return count;
  }

  get paginas(): number[] {
    return Array.from({ length: this.totalPaginas }, (_, index) => index + 1);
  }

  async onFileSelected(event: Event) {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    if (!file) return;

    await this.loadPdfFile(file);
  }

  async criarDiario(): Promise<void> {
    const pdf = await PDFDocument.create();
    const serif = await pdf.embedFont(StandardFonts.TimesRoman);
    const serifBold = await pdf.embedFont(StandardFonts.TimesRomanBold);
    const ink = rgb(.17, .2, .16);
    const system = localStorage.getItem('pdfmaster_rpg_system') || 'Sistema da campanha';
    const isOrdem = system.toLowerCase().includes('ordem paranormal');
    const isCustom = !isOrdem && !system.toLowerCase().includes('d&d');
    const accent = isOrdem ? rgb(.55, .2, .19) : rgb(.62, .48, .25);
    const board = isOrdem ? rgb(.25, .12, .12) : isCustom ? rgb(.17, .24, .17) : rgb(.48, .34, .21);
    const paper = isOrdem ? rgb(.95, .92, .89) : isCustom ? rgb(.95, .95, .88) : rgb(.98, .97, .92);
    const campaign = localStorage.getItem('pdfmaster_rpg_campaign_name') || 'Minha campanha';

    const cover = pdf.addPage([595.28, 841.89]);
    cover.drawRectangle({x: 0, y: 0, width: 595.28, height: 841.89, color: board});
    cover.drawRectangle({x: 42, y: 30, width: 511.28, height: 781.89, color: paper, borderColor: accent, borderWidth: 1.5});
    cover.drawRectangle({x: 42, y: 30, width: 18, height: 781.89, color: board});
    cover.drawText(isOrdem ? 'DIÁRIO DE CAMPO' : 'DIÁRIO DA AVENTURA', {x: 82, y: 752, size: 18, font: serifBold, color: ink});
    cover.drawText(campaign.slice(0, 48), {x: 82, y: 718, size: 14, font: serif, color: accent, maxWidth: 430});
    cover.drawLine({start: {x: 82, y: 700}, end: {x: 520, y: 700}, thickness: 1.4, color: accent});
    const clip = rgb(.5, .52, .5);
    cover.drawLine({start: {x: 488, y: 812}, end: {x: 520, y: 800}, thickness: 2, color: clip});
    cover.drawLine({start: {x: 520, y: 800}, end: {x: 509, y: 766}, thickness: 2, color: clip});
    cover.drawLine({start: {x: 509, y: 766}, end: {x: 493, y: 772}, thickness: 2, color: clip});
    cover.drawLine({start: {x: 493, y: 772}, end: {x: 502, y: 798}, thickness: 2, color: clip});
    cover.drawText('Nome do personagem', {x: 64, y: 544, size: 13, font: serifBold, color: ink});
    cover.drawLine({start: {x: 64, y: 526}, end: {x: 520, y: 526}, thickness: 1, color: accent});
    cover.drawText(`Sistema: ${system.slice(0, 48)}`, {x: 64, y: 475, size: 13, font: serifBold, color: ink});
    cover.drawLine({start: {x: 64, y: 457}, end: {x: 520, y: 457}, thickness: 1, color: accent});
    cover.drawText('Jogador', {x: 64, y: 406, size: 13, font: serifBold, color: ink});
    cover.drawLine({start: {x: 64, y: 388}, end: {x: 520, y: 388}, thickness: 1, color: accent});
    cover.drawText(isOrdem ? 'Registre evidências, aliados e marcas do Outro Lado.' : 'Uma lembrança de cada sessão, pista e encontro.', {x: 64, y: 94, size: 12, font: serif, color: accent});

    const notes = pdf.addPage([595.28, 841.89]);
    const drawLinedPage = (page: typeof notes, title: string) => {
      page.drawRectangle({x: 0, y: 0, width: 595.28, height: 841.89, color: paper});
      page.drawRectangle({x: 30, y: 30, width: 535.28, height: 781.89, borderColor: accent, borderWidth: 1});
      page.drawText(title, {x: 56, y: 760, size: 21, font: serifBold, color: ink});
      page.drawLine({start: {x: 56, y: 742}, end: {x: 540, y: 742}, thickness: 2, color: accent});
      for (var y = 704; y >= 70; y -= 28) {
        page.drawLine({start: {x: 56, y}, end: {x: 540, y}, thickness: .45, color: rgb(.79, .76, .67)});
      }
    };
    drawLinedPage(notes, isOrdem ? 'Ocorrências e sanidade' : 'Crônica da sessão');
    drawLinedPage(pdf.addPage([595.28, 841.89]), isOrdem ? 'Agentes, pistas e rituais' : 'Pessoas, lugares e pistas');

    const bytes = await pdf.save();
    const blob = new Blob([bytes as unknown as BlobPart], {type: 'application/pdf'});
    await this.loadPdfFile(new File([blob], `Diário - ${campaign}.pdf`, {type: 'application/pdf'}));
  }

  abrirFluxoEntrega(): void {
    this.mostrarFluxoEntrega = true;
  }

  voltarParaEdicao(): void {
    this.mostrarFluxoEntrega = false;
  }

  async loadPdfFile(file: File): Promise<void> {

    this.arquivoSelecionado = file;
    this.mostrarFluxoEntrega = false;
    this.zoomAutomatico = true;
    this.escala = 1;
    this.pdfDoc = null;
    this.pdfCarregado = false;
    this.mostrarEstadoVazio = true;
    this.spanAtivoId = null;
    this.imagemAtivaId = null;
    this.modoCaneta = false;
    this.modoMarcaTexto = false;
    this.spansPorPagina.clear();
    this.imagensPorPagina.clear();
    this.tracosPorPagina.clear();
    this.paginasEmBranco.clear();
    this.spansDaPagina = [];
    this.imagensDaPagina = [];
    this.tracosDaPagina = [];
    this.sequenciaId = 0;
    this.limparCanvas();
    this.cdr.detectChanges();

    try {
      pdfjsLib.GlobalWorkerOptions.workerSrc = new URL('assets/pdfjs/pdf.worker.min.mjs', document.baseURI).toString();

      const fileUrl = URL.createObjectURL(file);
      this.pdfDoc = await pdfjsLib.getDocument({ url: fileUrl }).promise;
      this.totalPaginas = this.pdfDoc.numPages;
      this.paginaAtual = 1;
      this.pdfCarregado = true;
      this.mostrarEstadoVazio = false;
      this.cdr.detectChanges();

      await this.carregarOuRenderizarPagina(this.paginaAtual);
      this.cdr.detectChanges();
      setTimeout(() => this.renderizarMiniaturas());
    } catch (error: any) {
      console.error('[PDF] ERRO ao carregar:', error?.message || error);
      this.pdfDoc = null;
      this.pdfCarregado = false;
      this.mostrarEstadoVazio = true;
      this.spansDaPagina = [];
      this.limparCanvas();
      this.cdr.detectChanges();
    }
  }

  private async carregarOuRenderizarPagina(numPagina: number) {
    if (!this.pdfDoc) return;

    await this.calcularZoomAjustado(numPagina);

    const paginaIndex = numPagina - 1;

    if (this.spansPorPagina.has(paginaIndex)) {
      this.spansDaPagina = this.spansPorPagina.get(paginaIndex)!;
      this.imagensDaPagina = this.imagensPorPagina.get(paginaIndex) || [];
      this.tracosDaPagina = this.tracosPorPagina.get(paginaIndex) || [];
      this.reposicionarSpansDaPagina();
      this.spanAtivoId = null;
      this.imagemAtivaId = null;
      await this.renderizarApenasCanvas(numPagina);
      this.cdr.detectChanges();
      return;
    }

    this.imagensDaPagina = this.imagensPorPagina.get(paginaIndex) || [];
    this.tracosDaPagina = this.tracosPorPagina.get(paginaIndex) || [];
    await this.renderizarPagina(numPagina);
  }

  private async renderizarApenasCanvas(numPagina: number) {
    if (this.paginaEhEmBranco(numPagina)) {
      this.renderizarPaginaEmBranco(numPagina);
      this.reposicionarSpansDaPagina();
      return;
    }
    const page = await this.pdfDoc.getPage(numPagina);
    const canvas = this.canvasRef.nativeElement;
    const context = canvas.getContext('2d');
    if (!context) return;

    const viewport = page.getViewport({ scale: this.escala });
    canvas.height = viewport.height;
    canvas.width = viewport.width;
    await page.render({ canvas, canvasContext: context, viewport }).promise;
    this.reposicionarSpansDaPagina();
  }

  async renderizarPagina(numPagina: number) {
    if (!this.pdfDoc) return;

    if (this.paginaEhEmBranco(numPagina)) {
      this.renderizarPaginaEmBranco(numPagina);
      this.spansDaPagina = this.spansPorPagina.get(numPagina - 1) || [];
      this.imagensDaPagina = this.imagensPorPagina.get(numPagina - 1) || [];
      this.tracosDaPagina = this.tracosPorPagina.get(numPagina - 1) || [];
      this.reposicionarSpansDaPagina();
      this.cdr.detectChanges();
      return;
    }

    try {
      this.salvarEstadoDaPaginaAtual();
      const page = await this.pdfDoc.getPage(numPagina);
      const canvas = this.canvasRef.nativeElement;
      const context = canvas.getContext('2d');
      if (!context) return;

      const viewport = page.getViewport({ scale: this.escala });
      canvas.height = viewport.height;
      canvas.width = viewport.width;

      await page.render({ canvas, canvasContext: context, viewport }).promise;
      this.extrairTextosLocalmente(page, viewport, numPagina);
    } catch (error) {
      console.error('Erro ao renderizar página:', error);
      this.spansDaPagina = [];
      this.spanAtivoId = null;
      this.cdr.detectChanges();
    }
  }

  private extrairTextosLocalmente(page: any, viewport: any, numPagina: number) {
    page.getTextContent().then((textContent: any) => {
      const spans: SpanItem[] = [];

      for (const item of textContent.items) {
        if (!item.str || !item.str.trim()) continue;

        const transform = item.transform || [1, 0, 0, 1, 0, 0];
        const viewportTransform = pdfjsLib.Util.transform(viewport.transform, transform);
        const fontSize = Math.hypot(viewportTransform[2], viewportTransform[3]) || 12 * this.escala;
        const fontFamily = item.fontName || 'Arial';
        const bold = !!(fontFamily.toLowerCase().includes('bold') || (item as any).bold);
        const italic = !!(fontFamily.toLowerCase().includes('italic') || fontFamily.toLowerCase().includes('oblique') || (item as any).italic);

        const x = viewportTransform[4] || 0;
        const baseline = viewportTransform[5] || 0;
        const largura = (item.width || 0) * this.escala;
        const altura = Math.max(fontSize * 1.25, 12);
        const y = baseline - fontSize;
        if (largura <= 0 || altura <= 0) continue;

        const id = `span-${++this.sequenciaId}`;
        spans.push({
          id,
          text: item.str,
          textoOriginal: item.str,
          x,
          y,
          w: Math.max(largura + 4, 20),
          h: Math.max(altura + 2, 18),
          bbox: [x / this.escala, y / this.escala, (x + largura) / this.escala, (y + altura) / this.escala],
          modificado: false,
          fontFamily: this.mapearFonte(fontFamily),
           fontSize: Math.round(fontSize / this.escala),
          bold,
          italic,
          underline: false,
          strikeThrough: false,
          color: '#000000',
          textAlign: 'left',
          verticalAlign: 'middle',
        });
      }

      this.spansDaPagina = this.filtrarSpansSemSobreposicao(spans);
      this.spansPorPagina.set(numPagina - 1, this.spansDaPagina);
      this.spanAtivoId = null;
      this.cdr.detectChanges();
    }).catch((err: any) => {
      console.warn('Extração de texto local falhou:', err);
    });
  }

  private mapearFonte(nome: string): string {
    const lower = nome.toLowerCase();
    if (lower.includes('times')) return 'Times New Roman';
    if (lower.includes('courier')) return 'Courier New';
    if (lower.includes('georgia')) return 'Georgia';
    if (lower.includes('verdana')) return 'Verdana';
    if (lower.includes('helvetica')) return 'Helvetica';
    return 'Arial';
  }

  private filtrarSpansSemSobreposicao(spans: SpanItem[]): SpanItem[] {
    if (spans.length === 0) return spans;
    const ordenados = [...spans].sort((a, b) => a.x - b.x || a.y - b.y);
    const resultado: SpanItem[] = [];
    let anterior: SpanItem | null = null;

    for (const span of ordenados) {
      if (anterior && span.x < anterior.x + anterior.w && Math.abs(span.y - anterior.y) < 4) {
        anterior.text += span.text;
        anterior.textoOriginal += span.textoOriginal;
        anterior.w = span.x + span.w - anterior.x;
        anterior.bbox[2] = anterior.bbox[0] + (anterior.w / this.escala);
      } else {
        resultado.push(span);
        anterior = span;
      }
    }
    return resultado;
  }

  ativarSpan(id: string) {
    this.modoAdicionarTexto = false;
    this.modoAdicionarImagem = false;
    this.modoCaneta = false;
    this.modoMarcaTexto = false;
    this.imagemAtivaId = null;
    this.spanAtivoId = id;
    const span = this.spanAtivo;
    if (span && !span.fundo) span.fundo = this.amostrarFundoSpan(span);
    this.cdr.detectChanges();
  }

  private amostrarFundoSpan(span: SpanItem): string {
    const canvas = this.canvasRef?.nativeElement;
    const context = canvas?.getContext('2d');
    if (!context) return '#ffffff';
    const pontos = [
      [span.x + 2, span.y + 2],
      [span.x + span.w - 2, span.y + 2],
      [span.x + 2, span.y + span.h - 2],
      [span.x + span.w - 2, span.y + span.h - 2],
    ];
    const cores = pontos.map(([x, y]) => context.getImageData(
      Math.max(0, Math.min(canvas.width - 1, Math.round(x))),
      Math.max(0, Math.min(canvas.height - 1, Math.round(y))),
      1,
      1,
    ).data);
    const media = cores.reduce((total, cor) => [total[0] + cor[0], total[1] + cor[1], total[2] + cor[2]], [0, 0, 0]).map((valor) => Math.round(valor / cores.length));
    return `rgb(${media[0]}, ${media[1]}, ${media[2]})`;
  }

  ativarModoAdicionarTexto() {
    if (!this.pdfDoc || !this.canvasRef?.nativeElement?.width) return;
    this.modoAdicionarTexto = !this.modoAdicionarTexto;
    this.modoAdicionarImagem = false;
    this.modoCaneta = false;
    this.modoMarcaTexto = false;
    this.spanAtivoId = null;
    this.imagemAtivaId = null;
    this.cdr.detectChanges();
  }

  ativarModoEditarTexto() {
    this.modoAdicionarTexto = false;
    this.modoAdicionarImagem = false;
    this.modoCaneta = false;
    this.modoMarcaTexto = false;
    this.imagemAtivaId = null;
    this.cdr.detectChanges();
  }

  ativarModoCaneta() {
    if (!this.pdfDoc || !this.canvasRef?.nativeElement?.width) return;
    this.modoCaneta = !this.modoCaneta || this.modoMarcaTexto;
    this.modoMarcaTexto = false;
    this.modoBorracha = false;
    this.modoAdicionarTexto = false;
    this.modoAdicionarImagem = false;
    this.spanAtivoId = null;
    this.imagemAtivaId = null;
    this.cdr.detectChanges();
  }

  ativarModoMarcaTexto() {
    if (!this.pdfDoc || !this.canvasRef?.nativeElement?.width) return;
    this.modoMarcaTexto = !this.modoMarcaTexto;
    this.modoCaneta = false;
    this.modoBorracha = false;
    this.modoAdicionarTexto = false;
    this.modoAdicionarImagem = false;
    this.spanAtivoId = null;
    this.imagemAtivaId = null;
    this.cdr.detectChanges();
  }

  ativarBorracha() {
    if (!this.pdfDoc) return;
    this.modoBorracha = !this.modoBorracha;
    this.modoCaneta = false;
    this.modoMarcaTexto = false;
    this.modoAdicionarTexto = false;
    this.modoAdicionarImagem = false;
    this.spanAtivoId = null;
    this.imagemAtivaId = null;
    this.cdr.detectChanges();
  }

  desativarAnotacao() {
    this.modoCaneta = false;
    this.modoMarcaTexto = false;
    this.modoBorracha = false;
    this.tracoEmAndamento = null;
    this.cdr.detectChanges();
  }

  @HostListener('document:keydown.escape')
  sairDoModoAnotacao() { this.desativarAnotacao(); }

  desfazerUltimoTraco() {
    if (this.tracosDaPagina.length === 0) return;
    this.tracosDaPagina = this.tracosDaPagina.slice(0, -1);
    this.tracosPorPagina.set(this.paginaAtual - 1, this.tracosDaPagina);
    this.cdr.detectChanges();
  }

  alternarMiniaturas() {
    this.miniaturasAbertas = !this.miniaturasAbertas;
    if (this.miniaturasAbertas) setTimeout(() => this.renderizarMiniaturas());
  }

  irParaPagina(numero: number) {
    if (numero === this.paginaAtual) return;
    const delta = numero - this.paginaAtual;
    this.mudarPagina(delta);
  }

  private async renderizarMiniaturas() {
    if (!this.pdfDoc || !this.miniaturasAbertas || !this.thumbnailCanvases) return;
    const canvases = this.thumbnailCanvases.toArray();

    for (let index = 0; index < canvases.length; index++) {
      if (this.paginaEhEmBranco(index + 1)) {
        const dimensoes = this.paginasEmBranco.get(index);
        const canvas = canvases[index].nativeElement;
        canvas.width = Math.round((dimensoes?.width || 595) * Math.min(170 / (dimensoes?.width || 595), 225 / (dimensoes?.height || 842)));
        canvas.height = Math.round((dimensoes?.height || 842) * (canvas.width / (dimensoes?.width || 595)));
        const context = canvas.getContext('2d');
        context?.clearRect(0, 0, canvas.width, canvas.height);
        continue;
      }
      const page = await this.pdfDoc.getPage(index + 1);
      const originalViewport = page.getViewport({ scale: 1 });
      const escalaMiniatura = Math.min(170 / originalViewport.width, 225 / originalViewport.height);
      const viewport = page.getViewport({ scale: escalaMiniatura });
      const canvas = canvases[index].nativeElement;
      canvas.width = viewport.width;
      canvas.height = viewport.height;
      const context = canvas.getContext('2d');
      if (context) await page.render({ canvas, canvasContext: context, viewport }).promise;
    }
  }

  adicionarTextoNoPonto(event: MouseEvent) {
    if (!this.modoAdicionarTexto || !this.pdfDoc) return;

    const target = event.target as HTMLElement;
    if (target.closest('.format-toolbar')) return;

    const canvas = this.canvasRef.nativeElement;
    const rect = canvas.getBoundingClientRect();
    const x = event.clientX - rect.left;
    const y = event.clientY - rect.top;
    if (x < 0 || y < 0 || x > rect.width || y > rect.height) return;

    this.removerTextoNovoVazio();

    const largura = Math.min(260, Math.max(160, rect.width - x - 12));
    const altura = 30;
    const id = `span-${++this.sequenciaId}`;
    const span: SpanItem = {
      id,
      text: '',
      textoOriginal: '',
      x,
      y,
      w: largura,
      h: altura,
      bbox: [x / this.escala, y / this.escala, (x + largura) / this.escala, (y + altura) / this.escala],
      modificado: true,
      fontFamily: 'Arial',
      fontSize: 12,
      bold: false,
      italic: false,
      underline: false,
      strikeThrough: false,
      color: '#000000',
      textAlign: 'left',
      verticalAlign: 'middle',
      novo: true,
    };

    this.spansDaPagina = [...this.spansDaPagina, span];
    this.spansPorPagina.set(this.paginaAtual - 1, this.spansDaPagina);
    this.spanAtivoId = id;
    event.stopPropagation();
    this.cdr.detectChanges();
    setTimeout(() => (document.querySelector('.inline-text-input') as HTMLInputElement | null)?.focus());
  }

  async adicionarPagina(): Promise<void> {
    if (!this.pdfDoc || !this.canvasRef?.nativeElement?.width) return;
    this.salvarEstadoDaPaginaAtual();
    const paginaIndex = this.totalPaginas;
    const dimensoes = {
      width: this.canvasRef.nativeElement.width / this.escala,
      height: this.canvasRef.nativeElement.height / this.escala,
    };
    this.paginasEmBranco.set(paginaIndex, dimensoes);
    this.spansPorPagina.set(paginaIndex, []);
    this.imagensPorPagina.set(paginaIndex, []);
    this.tracosPorPagina.set(paginaIndex, []);
    this.totalPaginas++;
    this.paginaAtual = this.totalPaginas;
    this.spansDaPagina = [];
    this.imagensDaPagina = [];
    this.tracosDaPagina = [];
    this.spanAtivoId = null;
    this.imagemAtivaId = null;
    await this.carregarOuRenderizarPagina(this.paginaAtual);
    this.cdr.detectChanges();
    setTimeout(() => this.renderizarMiniaturas());
  }

  async verificarOverflowTexto(span: SpanItem, event: Event): Promise<void> {
    this.marcarModificado(span);
    if (!span.novo) return;
    const input = event.target as HTMLTextAreaElement;
    span.h = Math.max(30, input.scrollHeight);
    const alturaPagina = this.canvasRef?.nativeElement?.height || 0;
    if (!alturaPagina || span.y + span.h <= alturaPagina - 18) return;

    const texto = span.text;
    this.spansDaPagina = this.spansDaPagina.filter((item) => item.id !== span.id);
    this.spansPorPagina.set(this.paginaAtual - 1, this.spansDaPagina);
    await this.adicionarPagina();
    span.text = texto;
    span.x = 24;
    span.y = 24;
    span.h = Math.min(120, Math.max(30, input.scrollHeight));
    this.atualizarBboxSpan(span);
    this.spansDaPagina = [span];
    this.spansPorPagina.set(this.paginaAtual - 1, this.spansDaPagina);
    this.spanAtivoId = span.id;
    this.cdr.detectChanges();
    setTimeout(() => (document.querySelector('.inline-text-input') as HTMLTextAreaElement | null)?.focus());
  }

  iniciarTraco(event: PointerEvent) {
    if (this.modoBorracha) {
      this.apagarTracoMaisProximo(event);
      return;
    }
    if ((!this.modoCaneta && !this.modoMarcaTexto) || !this.pdfDoc) return;
    event.preventDefault();
    event.stopPropagation();
    const ponto = this.obterPontoDaCaneta(event);
    if (!ponto) return;
    const svg = event.currentTarget as SVGElement;
    svg.setPointerCapture(event.pointerId);
    this.tracoEmAndamento = {
      pontos: [ponto],
       cor: this.modoMarcaTexto ? this.corMarcaTexto : this.corCaneta,
      largura: this.modoMarcaTexto ? 16 : this.larguraCaneta,
      opacidade: this.modoMarcaTexto ? 0.38 : 1,
    };
    this.tracosDaPagina = [...this.tracosDaPagina, this.tracoEmAndamento];
  }

  private apagarTracoMaisProximo(event: PointerEvent) {
    const ponto = this.obterPontoDaCaneta(event);
    if (!ponto) return;
    const limite = 18 / this.escala;
    let indice = -1;
    let menorDistancia = limite;
    this.tracosDaPagina.forEach((traco, tracoIndex) => traco.pontos.forEach((item) => {
      const distancia = Math.hypot(item.x - ponto.x, item.y - ponto.y);
      if (distancia < menorDistancia) { menorDistancia = distancia; indice = tracoIndex; }
    }));
    if (indice < 0) return;
    this.tracosDaPagina = this.tracosDaPagina.filter((_, index) => index !== indice);
    this.tracosPorPagina.set(this.paginaAtual - 1, this.tracosDaPagina);
    this.cdr.detectChanges();
  }

  continuarTraco(event: PointerEvent) {
    if (!this.tracoEmAndamento) return;
    event.preventDefault();
    const ponto = this.obterPontoDaCaneta(event);
    if (!ponto) return;
    const pontos = this.tracoEmAndamento.pontos;
    const ultimo = pontos[pontos.length - 1];
    if (Math.hypot(ponto.x - ultimo.x, ponto.y - ultimo.y) < 0.5) return;
    pontos.push(ponto);
    this.cdr.detectChanges();
  }

  finalizarTraco(event: PointerEvent) {
    if (!this.tracoEmAndamento) return;
    event.preventDefault();
    this.tracosPorPagina.set(this.paginaAtual - 1, this.tracosDaPagina);
    this.tracoEmAndamento = null;
  }

  pontosDoTraco(traco: TracoCaneta): string {
    return traco.pontos.map((ponto) => `${ponto.x},${ponto.y}`).join(' ');
  }

  private obterPontoDaCaneta(event: PointerEvent): { x: number; y: number } | null {
    const svg = event.currentTarget as SVGElement;
    const rect = svg.getBoundingClientRect();
    if (!rect.width || !rect.height) return null;
    const larguraPagina = this.canvasRef.nativeElement.width / this.escala;
    const alturaPagina = this.canvasRef.nativeElement.height / this.escala;
    return {
      x: Math.max(0, Math.min(larguraPagina, (event.clientX - rect.left) / rect.width * larguraPagina)),
      y: Math.max(0, Math.min(alturaPagina, (event.clientY - rect.top) / rect.height * alturaPagina)),
    };
  }

  onImagemSelecionada(event: Event) {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    if (!file || !file.type.startsWith('image/')) return;

    const reader = new FileReader();
    reader.onload = () => {
      this.imagemPendente = typeof reader.result === 'string' ? reader.result : null;
      this.modoAdicionarImagem = this.imagemPendente !== null;
      this.modoAdicionarTexto = false;
      this.modoCaneta = false;
      this.modoMarcaTexto = false;
      this.cdr.detectChanges();
    };
    reader.readAsDataURL(file);
    input.value = '';
  }

  adicionarImagemNoPonto(event: MouseEvent) {
    if (!this.modoAdicionarImagem || !this.imagemPendente || !this.pdfDoc) return;
    const canvas = this.canvasRef.nativeElement;
    const rect = canvas.getBoundingClientRect();
    const x = event.clientX - rect.left;
    const y = event.clientY - rect.top;
    if (x < 0 || y < 0 || x > rect.width || y > rect.height) return;

    const largura = Math.min(240, rect.width - x - 12);
    const altura = largura * 0.65;
    const imagem: ImagemItem = {
      id: `imagem-${++this.sequenciaId}`,
      dataUrl: this.imagemPendente,
      x,
      y,
      w: largura,
      h: altura,
      bbox: [x / this.escala, y / this.escala, (x + largura) / this.escala, (y + altura) / this.escala],
      novo: true,
    };

    this.imagensDaPagina = [...this.imagensDaPagina, imagem];
    this.imagensPorPagina.set(this.paginaAtual - 1, this.imagensDaPagina);
    this.modoAdicionarImagem = false;
    this.modoMarcaTexto = false;
    this.imagemPendente = null;
    this.imagemAtivaId = imagem.id;
    this.spanAtivoId = null;
    event.stopPropagation();
    this.cdr.detectChanges();
  }

  interagirComPagina(event: MouseEvent) {
    if (this.modoCaneta || this.modoMarcaTexto) return;
    if (this.modoAdicionarImagem) {
      this.adicionarImagemNoPonto(event);
      return;
    }
    this.adicionarTextoNoPonto(event);
  }

  selecionarImagem(imagem: ImagemItem, event: MouseEvent) {
    this.imagemAtivaId = imagem.id;
    this.spanAtivoId = null;
    this.modoAdicionarImagem = false;
    event.stopPropagation();
    this.cdr.detectChanges();
  }

  iniciarArrasteImagem(event: PointerEvent, imagem: ImagemItem): void {
    if (event.button !== 0) return;
    event.preventDefault();
    event.stopPropagation();
    this.selecionarImagem(imagem, event as unknown as MouseEvent);
    this.imageDragState = { imagem, startX: event.clientX, startY: event.clientY, startLeft: imagem.x, startTop: imagem.y };
  }

  alterarTamanhoImagem(dimensao: 'w' | 'h', valor: number) {
    const imagem = this.imagemAtiva;
    if (!imagem || !Number.isFinite(valor) || valor < 10) return;
    const proporcao = imagem.w / imagem.h;
    if (dimensao === 'w') {
      imagem.w = valor;
      if (this.manterProporcaoImagem) imagem.h = valor / proporcao;
    } else {
      imagem.h = valor;
      if (this.manterProporcaoImagem) imagem.w = valor * proporcao;
    }
    this.atualizarBboxImagem(imagem);
  }

  removerImagemAtiva() {
    if (!this.imagemAtivaId) return;
    this.imagensDaPagina = this.imagensDaPagina.filter((imagem) => imagem.id !== this.imagemAtivaId);
    this.imagensPorPagina.set(this.paginaAtual - 1, this.imagensDaPagina);
    this.imagemAtivaId = null;
    this.cdr.detectChanges();
  }

  private atualizarBboxImagem(imagem: ImagemItem) {
    imagem.bbox = [
      imagem.x / this.escala,
      imagem.y / this.escala,
      (imagem.x + imagem.w) / this.escala,
      (imagem.y + imagem.h) / this.escala,
    ];
    this.imagensPorPagina.set(this.paginaAtual - 1, this.imagensDaPagina);
    this.cdr.detectChanges();
  }

  selecionarOuAdicionarTexto(id: string, event: MouseEvent) {
    if (this.modoAdicionarImagem) {
      this.adicionarImagemNoPonto(event);
      return;
    }
    if (this.modoAdicionarTexto) {
      this.adicionarTextoNoPonto(event);
      return;
    }
    if (this.modoMarcaTexto) {
      this.destacarTexto(id, event);
      return;
    }
    this.ativarSpan(id);
    event.stopPropagation();
  }

  destacarTexto(id: string, event?: MouseEvent) {
    const span = this.spansDaPagina.find((item) => item.id === id);
    if (!span) return;
    span.destacado = !span.destacado;
    if (span.destacado) span.corDestaque = this.corMarcaTexto;
    this.spansPorPagina.set(this.paginaAtual - 1, this.spansDaPagina);
    event?.stopPropagation();
    this.cdr.detectChanges();
  }

  deselecionarSpan(event?: MouseEvent) {
    if (event) {
      const target = event.target as HTMLElement;
      if (target.closest('.editable-text-block') || target.closest('.format-toolbar')) return;
    }
    this.removerTextoNovoVazio();
    this.spanAtivoId = null;
    this.imagemAtivaId = null;
    this.cdr.detectChanges();
  }

  private removerTextoNovoVazio() {
    const span = this.spanAtivo;
    if (!span?.novo || span.text.trim()) return;
    this.spansDaPagina = this.spansDaPagina.filter((item) => item.id !== span.id);
    this.spansPorPagina.set(this.paginaAtual - 1, this.spansDaPagina);
  }

  marcarModificado(span: SpanItem) {
    span.modificado = span.text !== span.textoOriginal;
  }

  iniciarRedimensionamentoSpan(event: PointerEvent, span: SpanItem, handle: HandlePosition) {
    event.preventDefault();
    event.stopPropagation();
    this.spanAtivoId = span.id;
    this.resizeState = {
      span,
      handle,
      startX: event.clientX,
      startY: event.clientY,
      startWidth: span.w,
      startHeight: span.h,
      startLeft: span.x,
      startTop: span.y,
    };
  }

  @HostListener('document:pointermove', ['$event'])
  redimensionarSpan(event: PointerEvent) {
    if (this.imageResizeState) {
      this.redimensionarImagemComAlca(event);
      return;
    }
    if (this.imageDragState) {
      const state = this.imageDragState;
      const larguraPagina = this.canvasRef.nativeElement.width;
      const alturaPagina = this.canvasRef.nativeElement.height;
      state.imagem.x = Math.max(0, Math.min(larguraPagina - state.imagem.w, state.startLeft + event.clientX - state.startX));
      state.imagem.y = Math.max(0, Math.min(alturaPagina - state.imagem.h, state.startTop + event.clientY - state.startY));
      this.atualizarBboxImagem(state.imagem);
      return;
    }
    const state = this.resizeState;
    if (!state) return;

    const dx = event.clientX - state.startX;
    const dy = event.clientY - state.startY;
    let width = state.startWidth;
    let height = state.startHeight;
    let left = state.startLeft;
    let top = state.startTop;

    if (state.handle.includes('e')) width = state.startWidth + dx;
    if (state.handle.includes('w')) { width = state.startWidth - dx; left = state.startLeft + dx; }
    if (state.handle.includes('s')) height = state.startHeight + dy;
    if (state.handle.includes('n')) { height = state.startHeight - dy; top = state.startTop + dy; }

    if (width < 40) { width = 40; if (state.handle.includes('w')) left = state.startLeft + state.startWidth - width; }
    if (height < 18) { height = 18; if (state.handle.includes('n')) top = state.startTop + state.startHeight - height; }

    state.span.x = left;
    state.span.y = top;
    state.span.w = width;
    state.span.h = height;
    if (this.manterProporcaoTexto) {
      const proporcao = state.startWidth / state.startHeight;
      if (Math.abs(dx) >= Math.abs(dy)) state.span.h = state.span.w / proporcao;
      else state.span.w = state.span.h * proporcao;
    }
    state.span.w = Math.max(40, state.span.w);
    state.span.h = Math.max(18, state.span.h);
    state.span.bbox = [state.span.x / this.escala, state.span.y / this.escala, (state.span.x + state.span.w) / this.escala, (state.span.y + state.span.h) / this.escala];
    state.span.modificado = true;
    this.cdr.detectChanges();
  }

  @HostListener('document:pointerup')
  finalizarRedimensionamentoSpan() {
    if (this.resizeState) this.salvarEstadoDaPaginaAtual();
    if (this.imageResizeState && this.imagemAtiva) this.atualizarBboxImagem(this.imagemAtiva);
    this.resizeState = null;
    this.imageResizeState = null;
    this.imageDragState = null;
  }

  iniciarRedimensionamentoImagem(event: PointerEvent, imagem: ImagemItem, handle: HandlePosition) {
    event.preventDefault();
    event.stopPropagation();
    this.imagemAtivaId = imagem.id;
    this.imageResizeState = {
      imagem,
      handle,
      startX: event.clientX,
      startY: event.clientY,
      startWidth: imagem.w,
      startHeight: imagem.h,
      startLeft: imagem.x,
      startTop: imagem.y,
    };
  }

  private redimensionarImagemComAlca(event: PointerEvent) {
    const state = this.imageResizeState;
    if (!state) return;
    const dx = event.clientX - state.startX;
    const dy = event.clientY - state.startY;
    let width = state.startWidth;
    let height = state.startHeight;
    let left = state.startLeft;
    let top = state.startTop;

    if (state.handle.includes('e')) width = state.startWidth + dx;
    if (state.handle.includes('w')) { width = state.startWidth - dx; left = state.startLeft + dx; }
    if (state.handle.includes('s')) height = state.startHeight + dy;
    if (state.handle.includes('n')) { height = state.startHeight - dy; top = state.startTop + dy; }

    if (this.manterProporcaoImagem) {
      const proporcao = state.startWidth / state.startHeight;
      if (Math.abs(dx) >= Math.abs(dy)) height = width / proporcao;
      else width = height * proporcao;
    }
    width = Math.max(30, width);
    height = Math.max(30, height);
    state.imagem.x = left;
    state.imagem.y = top;
    state.imagem.w = width;
    state.imagem.h = height;
    this.cdr.detectChanges();
  }

  private marcarModificadoPorFormatacao(span: SpanItem) {
    span.modificado = true;
  }

  alterarTamanhoTexto(dimensao: 'w' | 'h', valor: number) {
    const span = this.spanAtivo;
    if (!span || !Number.isFinite(valor) || valor < 20) return;
    const proporcao = span.w / span.h;
    if (dimensao === 'w') {
      span.w = valor;
      if (this.manterProporcaoTexto) span.h = valor / proporcao;
    } else {
      span.h = valor;
      if (this.manterProporcaoTexto) span.w = valor * proporcao;
    }
    span.bbox = [span.x / this.escala, span.y / this.escala, (span.x + span.w) / this.escala, (span.y + span.h) / this.escala];
    this.marcarModificadoPorFormatacao(span);
    this.cdr.detectChanges();
  }

  aplicarFonte(fonte: string) {
    const span = this.spanAtivo;
    if (span) { span.fontFamily = fonte; this.marcarModificadoPorFormatacao(span); }
  }

  aplicarTamanho(tamanho: number) {
    const span = this.spanAtivo;
    if (span) { span.fontSize = tamanho; this.marcarModificadoPorFormatacao(span); }
  }

  alternarNegrito() {
    const span = this.spanAtivo;
    if (span) { span.bold = !span.bold; this.marcarModificadoPorFormatacao(span); }
  }

  alternarItalico() {
    const span = this.spanAtivo;
    if (span) { span.italic = !span.italic; this.marcarModificadoPorFormatacao(span); }
  }

  alternarSublinhado() {
    const span = this.spanAtivo;
    if (span) { span.underline = !span.underline; this.marcarModificadoPorFormatacao(span); }
  }

  alternarTachado() {
    const span = this.spanAtivo;
    if (span) { span.strikeThrough = !span.strikeThrough; this.marcarModificadoPorFormatacao(span); }
  }

  aplicarCor(cor: string) {
    const span = this.spanAtivo;
    if (span) { span.color = cor; this.marcarModificadoPorFormatacao(span); }
  }

  alterarCorAnotacao(cor: string) {
    if (this.modoMarcaTexto) this.corMarcaTexto = cor;
    else this.corCaneta = cor;
  }

  aplicarCorMarcaTexto(cor: string) {
    this.corMarcaTexto = cor;
    this.cdr.detectChanges();
  }

  corDestaqueCss(span: SpanItem): string {
    const cor = span.corDestaque || this.corMarcaTexto;
    const match = /^#([0-9a-f]{6})$/i.exec(cor);
    if (!match) return 'rgba(255, 228, 92, .42)';
    const valor = Number.parseInt(match[1], 16);
    return `rgba(${(valor >> 16) & 255}, ${(valor >> 8) & 255}, ${valor & 255}, .42)`;
  }

  aplicarAlinhamento(alinhamento: 'left' | 'center' | 'right') {
    const span = this.spanAtivo;
    if (span) { span.textAlign = alinhamento; this.marcarModificadoPorFormatacao(span); }
  }

  aplicarAlinhamentoVertical(alinhamento: 'top' | 'middle' | 'bottom') {
    const span = this.spanAtivo;
    if (span) { span.verticalAlign = alinhamento; this.marcarModificadoPorFormatacao(span); }
  }

  limparFormatacao() {
    const span = this.spanAtivo;
    if (!span) return;
    span.fontFamily = 'Arial';
    span.fontSize = 12;
    span.bold = false;
    span.italic = false;
    span.underline = false;
    span.strikeThrough = false;
    span.color = '#000000';
    span.textAlign = 'left';
    span.verticalAlign = 'middle';
    this.marcarModificadoPorFormatacao(span);
  }

  getEstiloSpan(span: SpanItem, mostrarTexto = true): Record<string, string> {
    return {
      'font-family': span.fontFamily,
      'font-size': span.fontSize + 'px',
      'font-weight': span.bold ? 'bold' : 'normal',
      'font-style': span.italic ? 'italic' : 'normal',
      'text-decoration': [span.underline ? 'underline' : '', span.strikeThrough ? 'line-through' : ''].filter(Boolean).join(' ') || 'none',
      'color': mostrarTexto ? span.color : 'transparent',
      'background-color': mostrarTexto ? (span.fundo || '#ffffff') : 'transparent',
      'text-align': span.textAlign,
      'align-items': span.verticalAlign === 'top' ? 'flex-start' : span.verticalAlign === 'bottom' ? 'flex-end' : 'center',
      'justify-content': span.textAlign === 'center' ? 'center' : span.textAlign === 'right' ? 'flex-end' : 'flex-start',
      'padding': '0 3px',
    };
  }

  @HostListener('window:message', ['$event'])
  receberResultadoEntrega(event: MessageEvent): void {
    if (event.origin !== window.location.origin || !event.data || event.data.type !== 'rpg-pdf-delivery-result') return;
    const pendente = this.respostaEntregaPendente;
    if (!pendente) return;
    window.clearTimeout(pendente.timeout);
    this.respostaEntregaPendente = undefined;
    if (event.data.success === true) pendente.concluir();
    else pendente.falhar(typeof event.data.error === 'string' ? event.data.error : 'Não foi possível entregar o documento.');
  }

  private aguardarConfirmacaoDeEntrega(): Promise<void> {
    return new Promise((resolve, reject) => {
      const timeout = window.setTimeout(() => {
        this.respostaEntregaPendente = undefined;
        reject(new Error('A mesa não confirmou a entrega. Tente novamente.'));
      }, 30_000);
      this.respostaEntregaPendente = {
        concluir: () => resolve(),
        falhar: (motivo) => reject(new Error(motivo)),
        timeout,
      };
    });
  }

  private async entregarParaCampanha(blob: Blob, fileName: string): Promise<void> {
    if (window.parent === window) throw new Error('Abra este documento pela tela Documentos PDF da campanha para entregá-lo.');
    if (blob.size > 25 * 1024 * 1024) throw new Error('O PDF final precisa ter até 25 MB para ser entregue.');
    const bytes = new Uint8Array(await blob.arrayBuffer());
    let binary = '';
    const chunkSize = 0x8000;
    for (let offset = 0; offset < bytes.length; offset += chunkSize) {
      binary += String.fromCharCode(...bytes.subarray(offset, offset + chunkSize));
    }
    const confirmacao = this.aguardarConfirmacaoDeEntrega();
    window.parent.postMessage({ type: 'rpg-deliver-pdf', fileName, base64: btoa(binary) }, window.location.origin);
    await confirmacao;
  }

  async exportarPdf(entregar = false) {
    if (!this.arquivoSelecionado || this.exportandoPdf) return;
    if (entregar && !this.isMestre) return;

    this.salvarEstadoDaPaginaAtual();
    const spansModificados = Array.from(this.spansPorPagina.entries()).flatMap(
      ([pageIndex, spans]) =>
        spans
          .filter((span) => span.modificado)
          .map((span) => ({
            tipo: span.novo ? 'adicionar' : 'editar',
            text: span.text,
            textoOriginal: span.textoOriginal,
            pageIndex,
            bbox: [...span.bbox],
            fontFamily: span.fontFamily,
            fontSize: span.fontSize,
            bold: span.bold,
            italic: span.italic,
            underline: span.underline,
            strikeThrough: span.strikeThrough,
            color: span.color,
            textAlign: span.textAlign,
            verticalAlign: span.verticalAlign,
            novo: span.novo,
          })),
    );

    const imagensModificadas = Array.from(this.imagensPorPagina.entries()).flatMap(
      ([pageIndex, imagens]) => imagens.filter((imagem) => imagem.novo).map((imagem) => ({
        tipo: 'imagem',
        text: '',
        textoOriginal: '',
        pageIndex,
        bbox: [...imagem.bbox],
        imagemData: imagem.dataUrl,
      })),
    );
    const rabiscosModificados = [];
    const paginasAnotadas = new Set([...this.tracosPorPagina.keys(), ...this.spansPorPagina.keys()]);
    for (const pageIndex of paginasAnotadas) {
      const tracos = this.tracosPorPagina.get(pageIndex) || [];
      const destaques = (this.spansPorPagina.get(pageIndex) || []).filter((span) => span.destacado);
      if (tracos.length === 0 && destaques.length === 0) continue;
      const imagemData = await this.gerarImagemAnotacoes(pageIndex, tracos, destaques);
      if (!imagemData) continue;
       const viewport = await this.obterDimensoesPagina(pageIndex);
      rabiscosModificados.push({
        tipo: 'imagem',
        text: '',
        textoOriginal: '',
        pageIndex,
        bbox: [0, 0, viewport.width, viewport.height],
        imagemData,
      });
    }
    const modificacoes = [...spansModificados, ...imagensModificadas, ...rabiscosModificados];

    this.exportandoPdf = true;
    this.entregandoPdf = entregar;
    this.statusEntrega = '';
    this.mensagemExportacao = entregar ? 'Preparando documento para entrega...' : 'Preparando seu PDF...';
    this.cdr.detectChanges();

    try {
      const blob = modificacoes.length > 0
        ? await this.gerarPdfLocal(modificacoes)
        : new Blob([await this.arquivoSelecionado!.arrayBuffer()], { type: 'application/pdf' });
      const nomeOriginal = this.arquivoSelecionado?.name.replace(/\.pdf$/i, '') || 'Documento de RPG';
      const nomeArquivo = `${nomeOriginal}${modificacoes.length > 0 ? ' - revisado' : entregar ? ' - cópia' : ''}.pdf`;
      await this.localPdfStorage.savePdf(blob, nomeArquivo);
      if (entregar) {
        this.mensagemExportacao = 'Entregando para a campanha...';
        await this.entregarParaCampanha(blob, nomeArquivo);
        this.statusEntrega = 'Documento entregue à campanha com sucesso.';
      } else {
        const url = URL.createObjectURL(blob);
        const link = document.createElement('a');
        link.href = url;
        link.download = nomeArquivo;
        link.click();
        URL.revokeObjectURL(url);
      }
    } catch (error) {
      console.error('Erro ao gerar PDF localmente:', error);
      const mensagem = error instanceof Error ? error.message : 'Não foi possível gerar o PDF.';
      this.statusEntrega = entregar ? mensagem : '';
      alert(mensagem);
    } finally {
      this.exportandoPdf = false;
      this.entregandoPdf = false;
      this.cdr.detectChanges();
    }
  }

  private async gerarPdfLocal(modificacoes: Array<Record<string, any>>): Promise<Blob> {
    const documento = await PDFDocument.load(await this.arquivoSelecionado!.arrayBuffer());
    const fonte = await documento.embedFont(StandardFonts.Helvetica);
    let paginas = documento.getPages();
    for (const [pageIndex, dimensoes] of this.paginasEmBranco) {
      if (pageIndex >= paginas.length) paginas.push(documento.addPage([dimensoes.width, dimensoes.height]));
    }

    for (const modificacao of modificacoes) {
      const pagina = paginas[modificacao['pageIndex'] ?? 0];
      const bbox = modificacao['bbox'] as number[] | undefined;
      if (!pagina || !bbox || bbox.length !== 4) continue;
      const [x0, y0, x1, y1] = bbox;
      const alturaPagina = pagina.getHeight();
      if (modificacao['tipo'] === 'imagem' && typeof modificacao['imagemData'] === 'string') {
        const imagem = /^data:image\/(png|jpeg|jpg);base64,(.+)$/i.exec(modificacao['imagemData']);
        if (!imagem) continue;
        const bytes = Uint8Array.from(atob(imagem[2]), (caractere) => caractere.charCodeAt(0));
        const incorporada = imagem[1].toLowerCase() === 'png' ? await documento.embedPng(bytes) : await documento.embedJpg(bytes);
        pagina.drawImage(incorporada, { x: x0, y: alturaPagina - y1, width: x1 - x0, height: y1 - y0 });
        continue;
      }

      const texto = String(modificacao['text'] || '').trim();
      if (!texto) continue;
      pagina.drawRectangle({ x: x0, y: alturaPagina - y1, width: x1 - x0, height: y1 - y0, color: rgb(1, 1, 1) });
      const tamanho = Math.min(144, Math.max(1, Number(modificacao['fontSize']) || 11));
      texto.split(/\r?\n/).forEach((linha, indice) => pagina.drawText(linha, {
        x: x0,
        y: alturaPagina - y1 + 2 + (tamanho * 1.2 * (texto.split(/\r?\n/).length - indice - 1)),
        size: tamanho,
        font: fonte,
        color: this.corPdf(modificacao['color']),
        maxWidth: x1 - x0,
      }));
    }

    const bytes = await documento.save();
    return new Blob([bytes as any], { type: 'application/pdf' });
  }

  private corPdf(cor: unknown) {
    const match = typeof cor === 'string' ? /^#([0-9a-f]{6})$/i.exec(cor) : null;
    if (!match) return rgb(0, 0, 0);
    const valor = Number.parseInt(match[1], 16);
    return rgb(((valor >> 16) & 255) / 255, ((valor >> 8) & 255) / 255, (valor & 255) / 255);
  }

  mudarPagina(delta: number) {
    const novaPagina = this.paginaAtual + delta;
    if (novaPagina >= 1 && novaPagina <= this.totalPaginas) {
      this.removerTextoNovoVazio();
      this.salvarEstadoDaPaginaAtual();
      this.paginaAtual = novaPagina;
      this.spanAtivoId = null;
      this.imagemAtivaId = null;
      this.carregarOuRenderizarPagina(this.paginaAtual);
    }
  }

  alterarZoom(delta: number) {
    const novaEscala = Math.min(2.5, Math.max(0.4, this.escala + delta));
    if (novaEscala === this.escala) return;
    this.zoomAutomatico = false;
    this.escala = Number(novaEscala.toFixed(1));
    this.removerTextoNovoVazio();
    this.salvarEstadoDaPaginaAtual();
    this.spanAtivoId = null;
    this.carregarOuRenderizarPagina(this.paginaAtual);
  }

  async ajustarZoomAoConteiner(): Promise<void> {
    this.zoomAutomatico = true;
    await this.reajustarZoomAutomatico();
  }

  private async calcularZoomAjustado(numPagina: number): Promise<boolean> {
    if (!this.zoomAutomatico || !this.pdfDoc || !this.canvasAreaRef) return false;
    const area = this.canvasAreaRef.nativeElement;
    const estilos = getComputedStyle(area);
    const paddingHorizontal = Number.parseFloat(estilos.paddingLeft) + Number.parseFloat(estilos.paddingRight);
    const paddingVertical = Number.parseFloat(estilos.paddingTop) + Number.parseFloat(estilos.paddingBottom);
    const larguraDisponivel = Math.max(200, area.clientWidth - paddingHorizontal - 24);
    const alturaDisponivel = Math.max(200, area.clientHeight - paddingVertical - 24);
    const dimensoes = await this.obterDimensoesPagina(numPagina - 1);
    const escalaLargura = larguraDisponivel / dimensoes.width;
    const escalaAltura = alturaDisponivel / dimensoes.height;
    const escala = Math.min(escalaLargura, escalaAltura);
    if (Math.abs(escala - this.escala) < 0.025) return false;
    // Arredonda para baixo para garantir que a página inteira apareça sem rolagem.
    this.escala = Math.max(0.2, Math.floor(escala * 100) / 100);
    return true;
  }

  private async reajustarZoomAutomatico(): Promise<void> {
    if (!this.zoomAutomatico || !this.pdfDisponivel || this.reajusteEmAndamento) return;
    this.reajusteEmAndamento = true;
    try {
      const mudou = await this.calcularZoomAjustado(this.paginaAtual);
      if (!mudou) return;
      this.salvarEstadoDaPaginaAtual();
      if (this.spansPorPagina.has(this.paginaAtual - 1)) {
        this.reposicionarSpansDaPagina();
        await this.renderizarApenasCanvas(this.paginaAtual);
      } else {
        await this.renderizarPagina(this.paginaAtual);
      }
      this.cdr.detectChanges();
    } finally {
      this.reajusteEmAndamento = false;
    }
  }

  private salvarEstadoDaPaginaAtual() {
    if (this.spansDaPagina.length > 0) {
      this.spansPorPagina.set(this.paginaAtual - 1, [...this.spansDaPagina]);
    }
    this.imagensPorPagina.set(this.paginaAtual - 1, [...this.imagensDaPagina]);
    this.tracosPorPagina.set(this.paginaAtual - 1, [...this.tracosDaPagina]);
  }

  private async gerarImagemAnotacoes(pageIndex: number, tracos: TracoCaneta[], destaques: SpanItem[]): Promise<string | null> {
    const viewport = await this.obterDimensoesPagina(pageIndex);
    const canvas = document.createElement('canvas');
    canvas.width = Math.ceil(viewport.width);
    canvas.height = Math.ceil(viewport.height);
    const context = canvas.getContext('2d');
    if (!context) return null;

    for (const destaque of destaques) {
      const [x0, y0, x1, y1] = destaque.bbox;
       context.fillStyle = this.corDestaqueCss(destaque);
      context.fillRect(x0, y0, x1 - x0, y1 - y0);
    }

    context.lineCap = 'round';
    context.lineJoin = 'round';
    for (const traco of tracos) {
      if (traco.pontos.length === 0) continue;
      context.strokeStyle = traco.cor;
      context.globalAlpha = traco.opacidade;
      context.lineWidth = traco.largura / this.escala;
      context.beginPath();
      context.moveTo(traco.pontos[0].x, traco.pontos[0].y);
      for (const ponto of traco.pontos.slice(1)) context.lineTo(ponto.x, ponto.y);
      if (traco.pontos.length === 1) context.lineTo(traco.pontos[0].x + 0.1, traco.pontos[0].y + 0.1);
      context.stroke();
    }
    context.globalAlpha = 1;
    return canvas.toDataURL('image/png');
  }

  private reposicionarSpansDaPagina() {
    for (const span of this.spansDaPagina) {
      span.x = span.bbox[0] * this.escala;
      span.y = span.bbox[1] * this.escala;
      span.w = Math.max((span.bbox[2] - span.bbox[0]) * this.escala, 20);
      span.h = Math.max((span.bbox[3] - span.bbox[1]) * this.escala, 18);
    }
    for (const imagem of this.imagensDaPagina) {
      imagem.x = imagem.bbox[0] * this.escala;
      imagem.y = imagem.bbox[1] * this.escala;
      imagem.w = (imagem.bbox[2] - imagem.bbox[0]) * this.escala;
      imagem.h = (imagem.bbox[3] - imagem.bbox[1]) * this.escala;
    }
  }

  private paginaEhEmBranco(numPagina: number): boolean {
    return !!this.pdfDoc && numPagina > this.pdfDoc.numPages && this.paginasEmBranco.has(numPagina - 1);
  }

  private renderizarPaginaEmBranco(numPagina: number): void {
    const canvas = this.canvasRef.nativeElement;
    const dimensoes = this.paginasEmBranco.get(numPagina - 1) || { width: 595, height: 842 };
    canvas.width = Math.round(dimensoes.width * this.escala);
    canvas.height = Math.round(dimensoes.height * this.escala);
    const context = canvas.getContext('2d');
    if (!context) return;
    context.fillStyle = '#ffffff';
    context.fillRect(0, 0, canvas.width, canvas.height);
  }

  private async obterDimensoesPagina(pageIndex: number): Promise<{ width: number; height: number }> {
    const paginaEmBranco = this.paginasEmBranco.get(pageIndex);
    if (paginaEmBranco) return paginaEmBranco;
    const page = await this.pdfDoc.getPage(pageIndex + 1);
    const viewport = page.getViewport({ scale: 1 });
    return { width: viewport.width, height: viewport.height };
  }

  private atualizarBboxSpan(span: SpanItem): void {
    span.bbox = [
      span.x / this.escala,
      span.y / this.escala,
      (span.x + span.w) / this.escala,
      (span.y + span.h) / this.escala,
    ];
  }

  private limparCanvas() {
    const canvas = this.canvasRef?.nativeElement;
    if (!canvas) return;
    canvas.width = 0;
    canvas.height = 0;
  }
}
