PRAGMA foreign_keys = ON;

-- 1. KATEGORIE
CREATE TABLE categories (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  description TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

-- 2. MARKI
CREATE TABLE brands (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE,
  slug TEXT NOT NULL UNIQUE
);

-- 3. PRODUKTY
-- Kazda konfiguracja produktu (np. 8/256 GB) moze byc osobnym rekordem.
CREATE TABLE products (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  category_id INTEGER NOT NULL,
  brand_id INTEGER NOT NULL,
  model_name TEXT NOT NULL,
  variant_name TEXT,
  slug TEXT NOT NULL UNIQUE,
  ean TEXT UNIQUE,
  release_year INTEGER,
  description TEXT,
  image_url TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE(id, category_id),
  FOREIGN KEY (category_id) REFERENCES categories(id),
  FOREIGN KEY (brand_id) REFERENCES brands(id)
);

-- 4. DEFINICJE PARAMETROW TECHNICZNYCH
CREATE TABLE spec_definitions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  category_id INTEGER NOT NULL,
  spec_key TEXT NOT NULL,
  label TEXT NOT NULL,
  data_type TEXT NOT NULL CHECK (
    data_type IN ('text', 'number', 'boolean')
  ),
  unit TEXT,
  filterable INTEGER NOT NULL DEFAULT 0 CHECK (filterable IN (0, 1)),
  sortable INTEGER NOT NULL DEFAULT 0 CHECK (sortable IN (0, 1)),
  display_order INTEGER NOT NULL DEFAULT 0,
  UNIQUE(category_id, spec_key),
  -- Potrzebne do zlozonego klucza obcego w product_specs.
  UNIQUE(id, category_id),
  FOREIGN KEY (category_id) REFERENCES categories(id)
);

-- 5. WARTOSCI PARAMETROW PRODUKTOW
-- category_id zapewnia zgodnosc kategorii produktu i definicji parametru.
CREATE TABLE product_specs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_id INTEGER NOT NULL,
  spec_definition_id INTEGER NOT NULL,
  category_id INTEGER NOT NULL,
  value_text TEXT,
  value_number REAL,
  value_boolean INTEGER CHECK (
    value_boolean IS NULL OR value_boolean IN (0, 1)
  ),
  verified_at TEXT,
  UNIQUE(product_id, spec_definition_id),
  FOREIGN KEY (product_id, category_id)
    REFERENCES products(id, category_id) ON DELETE CASCADE,
  FOREIGN KEY (spec_definition_id, category_id)
    REFERENCES spec_definitions(id, category_id),
  CHECK (
    (value_text IS NOT NULL) +
    (value_number IS NOT NULL) +
    (value_boolean IS NOT NULL) = 1
  )
);

-- 6. ZRODLA DANYCH
CREATE TABLE data_sources (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  source_url TEXT,
  source_type TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 7. POCHODZENIE SPECYFIKACJI
CREATE TABLE product_spec_sources (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_spec_id INTEGER NOT NULL,
  source_id INTEGER NOT NULL,
  source_url TEXT,
  checked_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  notes TEXT,
  FOREIGN KEY (product_spec_id) REFERENCES product_specs(id) ON DELETE CASCADE,
  FOREIGN KEY (source_id) REFERENCES data_sources(id)
);

-- 8. SKLEPY
CREATE TABLE stores (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE,
  slug TEXT NOT NULL UNIQUE,
  website_url TEXT
);

-- 9. AKTUALNE OFERTY
CREATE TABLE product_offers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_id INTEGER NOT NULL,
  store_id INTEGER NOT NULL,
  price REAL NOT NULL CHECK (price >= 0),
  currency TEXT NOT NULL DEFAULT 'PLN',
  product_url TEXT NOT NULL,
  affiliate_url TEXT,
  availability TEXT,
  checked_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  FOREIGN KEY (product_id) REFERENCES products(id),
  FOREIGN KEY (store_id) REFERENCES stores(id)
);

-- 10. HISTORIA CEN
CREATE TABLE price_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  offer_id INTEGER NOT NULL,
  price REAL NOT NULL CHECK (price >= 0),
  recorded_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (offer_id) REFERENCES product_offers(id) ON DELETE CASCADE
);

-- 11. RANKINGI
CREATE TABLE rankings (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  category_id INTEGER NOT NULL,
  title TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  description TEXT,
  published_at TEXT,
  is_published INTEGER NOT NULL DEFAULT 0 CHECK (is_published IN (0, 1)),
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (category_id) REFERENCES categories(id)
);

-- 12. PRODUKTY W RANKINGACH
CREATE TABLE ranking_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ranking_id INTEGER NOT NULL,
  product_id INTEGER NOT NULL,
  position INTEGER NOT NULL CHECK (position > 0),
  editorial_score REAL CHECK (
    editorial_score IS NULL OR editorial_score BETWEEN 0 AND 10
  ),
  verdict TEXT,
  UNIQUE(ranking_id, product_id),
  UNIQUE(ranking_id, position),
  FOREIGN KEY (ranking_id) REFERENCES rankings(id) ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(id)
);

-- INDEKSY PRZYSPIESZAJACE WYSZUKIWANIE
CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_products_brand ON products(brand_id);
CREATE INDEX idx_products_active ON products(is_active);
CREATE INDEX idx_products_model ON products(model_name);

-- Indeksy zlozone zaczynaja sie od spec_definition_id,
-- dlatego osobny indeks tylko na tej kolumnie nie jest potrzebny.
CREATE INDEX idx_specs_number ON product_specs(spec_definition_id, value_number);
CREATE INDEX idx_specs_text ON product_specs(spec_definition_id, value_text);
CREATE INDEX idx_specs_boolean ON product_specs(spec_definition_id, value_boolean);

CREATE INDEX idx_product_spec_sources_source ON product_spec_sources(source_id);

CREATE INDEX idx_offers_product ON product_offers(product_id);
CREATE INDEX idx_offers_store ON product_offers(store_id);
CREATE INDEX idx_offers_price ON product_offers(price);
CREATE INDEX idx_price_history_date ON price_history(offer_id, recorded_at);

-- UNIQUE(ranking_id, position) tworzy juz indeks dla tych kolumn.
-- Ten indeks pomaga natomiast wyszukiwac produkty we wszystkich rankingach.
CREATE INDEX idx_ranking_items_product ON ranking_items(product_id);

-- PIERWSZE 9 KATEGORII ELECTRORANK
INSERT INTO categories (name, slug) VALUES
('Smartfony i tablety', 'smartfony-tablety'),
('Telewizory i projektory', 'telewizory-projektory'),
('Komputery i laptopy', 'komputery-laptopy'),
('Gaming', 'gaming'),
('Duże AGD', 'duze-agd'),
('Małe AGD', 'male-agd'),
('Audio', 'audio'),
('Foto i wideo', 'foto-wideo'),
('Smart home i sieć', 'smart-home-siec');

-- TRIGGERY: typ wartosci musi odpowiadac definicji parametru.
CREATE TRIGGER trg_product_specs_validate_insert
BEFORE INSERT ON product_specs
FOR EACH ROW
WHEN NOT EXISTS (
  SELECT 1
  FROM spec_definitions d
  WHERE d.id = NEW.spec_definition_id
    AND d.category_id = NEW.category_id
    AND (
      (d.data_type = 'text' AND NEW.value_text IS NOT NULL
        AND NEW.value_number IS NULL AND NEW.value_boolean IS NULL)
      OR
      (d.data_type = 'number' AND NEW.value_text IS NULL
        AND NEW.value_number IS NOT NULL AND NEW.value_boolean IS NULL)
      OR
      (d.data_type = 'boolean' AND NEW.value_text IS NULL
        AND NEW.value_number IS NULL AND NEW.value_boolean IS NOT NULL)
    )
)
BEGIN
  SELECT RAISE(ABORT, 'Invalid product spec: value type or category mismatch');
END;

CREATE TRIGGER trg_product_specs_validate_update
BEFORE UPDATE ON product_specs
FOR EACH ROW
WHEN NOT EXISTS (
  SELECT 1
  FROM spec_definitions d
  WHERE d.id = NEW.spec_definition_id
    AND d.category_id = NEW.category_id
    AND (
      (d.data_type = 'text' AND NEW.value_text IS NOT NULL
        AND NEW.value_number IS NULL AND NEW.value_boolean IS NULL)
      OR
      (d.data_type = 'number' AND NEW.value_text IS NULL
        AND NEW.value_number IS NOT NULL AND NEW.value_boolean IS NULL)
      OR
      (d.data_type = 'boolean' AND NEW.value_text IS NULL
        AND NEW.value_number IS NULL AND NEW.value_boolean IS NOT NULL)
    )
)
BEGIN
  SELECT RAISE(ABORT, 'Invalid product spec: value type or category mismatch');
END;
