
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type"
};

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json; charset=utf-8"
    }
  });
}

function getPositiveInt(value, fallback, max) {
  const number = Number.parseInt(value, 10);
  if (!Number.isFinite(number) || number < 1) return fallback;
  return Math.min(number, max);
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, { headers: corsHeaders });
    }

    if (request.method !== "GET") {
      return json({ error: "Method not allowed" }, 405);
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "") || "/";

    try {
      // 1. HEALTH CHECK
      if (path === "/api/health") {
        const result = await env.DB.prepare(
          "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name"
        ).all();

        return json({
          status: "ok",
          project: "ElectroRank",
          database: "connected",
          tables: result.results
        });
      }

      // 2. CATEGORIES
      if (path === "/api/categories") {
        const result = await env.DB.prepare(`
          SELECT
            c.id,
            c.name,
            c.slug,
            c.description,
            COUNT(p.id) AS product_count
          FROM categories c
          LEFT JOIN products p
            ON p.category_id = c.id
            AND p.is_active = 1
          WHERE c.is_active = 1
          GROUP BY c.id
          ORDER BY c.id
        `).all();

        return json({
          categories: result.results
        });
      }

      // 3. PRODUCTS LIST AND SEARCH
      if (path === "/api/products") {
        const category = url.searchParams.get("category");
        const brand = url.searchParams.get("brand");
        const search = url.searchParams.get("q");
        const minPrice = url.searchParams.get("minPrice");
        const maxPrice = url.searchParams.get("maxPrice");

        const page = getPositiveInt(
          url.searchParams.get("page"), 1, 100000
        );

        const limit = getPositiveInt(
          url.searchParams.get("limit"), 20, 100
        );

        const offset = (page - 1) * limit;

        const conditions = ["p.is_active = 1"];
        const bindings = [];

        if (category) {
          conditions.push("c.slug = ?");
          bindings.push(category);
        }

        if (brand) {
          conditions.push("b.slug = ?");
          bindings.push(brand);
        }

        if (search && search.trim()) {
          conditions.push(
            "(p.model_name LIKE ? OR p.variant_name LIKE ? OR b.name LIKE ?)"
          );

          const term = `%${search.trim()}%`;
          bindings.push(term, term, term);
        }

        if (minPrice !== null) {
          const value = Number(minPrice);
          if (!Number.isFinite(value) || value < 0) {
            return json({ error: "Invalid minPrice" }, 400);
          }

          conditions.push(`
            EXISTS (
              SELECT 1 FROM product_offers po
              WHERE po.product_id = p.id
                AND po.is_active = 1
                AND po.price >= ?
            )
          `);
          bindings.push(value);
        }

        if (maxPrice !== null) {
          const value = Number(maxPrice);
          if (!Number.isFinite(value) || value < 0) {
            return json({ error: "Invalid maxPrice" }, 400);
          }

          conditions.push(`
            EXISTS (
              SELECT 1 FROM product_offers po
              WHERE po.product_id = p.id
                AND po.is_active = 1
                AND po.price <= ?
            )
          `);
          bindings.push(value);
        }

        const where = conditions.join(" AND ");

        const sortOptions = {
          name: "p.model_name ASC",
          newest: "p.release_year DESC, p.id DESC",
          price_asc: "min_price ASC",
          price_desc: "min_price DESC"
        };

        const sort = url.searchParams.get("sort") || "name";
        const orderBy = sortOptions[sort];

        if (!orderBy) {
          return json({ error: "Invalid sort parameter" }, 400);
        }

        const count = await env.DB.prepare(`
          SELECT COUNT(*) AS total
          FROM products p
          JOIN brands b ON b.id = p.brand_id
          JOIN categories c ON c.id = p.category_id
          WHERE ${where}
        `).bind(...bindings).first();

        const result = await env.DB.prepare(`
          SELECT
            p.id,
            p.model_name,
            p.variant_name,
            p.slug,
            p.ean,
            p.release_year,
            p.image_url,
            b.name AS brand,
            b.slug AS brand_slug,
            c.name AS category,
            c.slug AS category_slug,
            (
              SELECT MIN(po.price)
              FROM product_offers po
              WHERE po.product_id = p.id
                AND po.is_active = 1
            ) AS min_price
          FROM products p
          JOIN brands b ON b.id = p.brand_id
          JOIN categories c ON c.id = p.category_id
          WHERE ${where}
          ORDER BY ${orderBy}
          LIMIT ? OFFSET ?
        `).bind(...bindings, limit, offset).all();

        return json({
          products: result.results,
          pagination: {
            page,
            limit,
            total: count.total,
            pages: Math.ceil(count.total / limit)
          }
        });
      }

      // 4. SINGLE PRODUCT DETAILS
      if (path.startsWith("/api/products/")) {
        const slug = decodeURIComponent(
          path.slice("/api/products/".length)
        );

        if (!slug || slug.includes("/")) {
          return json({ error: "Invalid product slug" }, 400);
        }

        const product = await env.DB.prepare(`
          SELECT
            p.*,
            b.name AS brand,
            b.slug AS brand_slug,
            c.name AS category,
            c.slug AS category_slug
          FROM products p
          JOIN brands b ON b.id = p.brand_id
          JOIN categories c ON c.id = p.category_id
          WHERE p.slug = ?
            AND p.is_active = 1
        `).bind(slug).first();

        if (!product) {
          return json({ error: "Product not found" }, 404);
        }

        const specs = await env.DB.prepare(`
          SELECT
            d.spec_key,
            d.label,
            d.data_type,
            d.unit,
            s.value_text,
            s.value_number,
            s.value_boolean,
            s.verified_at
          FROM product_specs s
          JOIN spec_definitions d
            ON d.id = s.spec_definition_id
          WHERE s.product_id = ?
          ORDER BY d.display_order, d.label
        `).bind(product.id).all();

        const images = await env.DB.prepare(`
          SELECT
            id,
            image_url,
            alt_text,
            sort_order,
            is_primary,
            source_url
          FROM product_images
          WHERE product_id = ?
          ORDER BY is_primary DESC, sort_order ASC, id ASC
        `).bind(product.id).all();
        const offers = await env.DB.prepare(`
          SELECT
            po.id,
            st.name AS store,
            st.slug AS store_slug,
            po.price,
            po.currency,
            po.product_url,
            po.affiliate_url,
            po.availability,
            po.checked_at
          FROM product_offers po
          JOIN stores st ON st.id = po.store_id
          WHERE po.product_id = ?
            AND po.is_active = 1
          ORDER BY po.price ASC
        `).bind(product.id).all();

                return json({
          product,
          specs: specs.results,
          images: images.results,
          offers: offers.results
        });
      }

      return json({
        error: "Endpoint not found"
      }, 404);

    } catch (error) {
      return json({
        error: "Internal server error"
      }, 500);
    }
  }
};
