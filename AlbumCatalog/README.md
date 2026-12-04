# Album Catalog

App per macOS High Sierra (10.13) che trasforma le foto di album fotografici stampati, fotografate con l'iPhone, in un unico catalogo PDF con un separatore per ogni album.

## Compilare (una volta sola)

1. Installa **Xcode 10.1** (o solo i suoi *Command Line Tools*) da https://developer.apple.com/download/more/ (serve un Apple ID gratuito).
2. Apri Xcode una volta e accetta la licenza. Se usi solo i Command Line Tools salta questo passo.
3. Decomprimi `AlbumCatalog.zip`, apri il Terminale e lancia:

```
cd percorso/della/cartella/AlbumCatalog
bash build.sh
```

Alla fine si apre la cartella `build` con **Album Catalog.app**. Al primo avvio fai clic destro > Apri.
Se compaiono errori in compilazione, copiali e mandameli.

## Uso

1. **Nuovo** per creare un album (es. "Vacanze 1987"). Ordina gli album con **Sposta su / Sposta giù**: l'ordine è quello del catalogo.
2. **Aggiungi foto…**: scegli i JPEG/HEIC scattati con l'iPhone. Per ognuno si apre l'editor:
   - gli angoli vengono proposti in automatico; trascina i 4 punti o clicca vicino a un angolo per correggerli;
   - l'anteprima a destra mostra la foto raddrizzata (correzione prospettica);
   - l'orientamento viene scelto provando le 4 rotazioni e tenendo quella con più volti dritti; senza volti non ruota. Usa ↺ ↻ per correggere a mano;
   - **Salva nell'album** o **Salta**.
3. A destra scegli titolo, sottotitolo, font (titoli e testo), formato pagina e foto per pagina. Al centro le foto sono mostrate come miniature: selezionane una per rimuoverla o spostarla con **Prima / Dopo**.
4. **Esporta PDF…** crea copertina, indice, una pagina separatore per ogni album e le pagine con le foto.

I dati sono in `~/Documents/AlbumCatalog` (`library.json` e cartella `photos`).
