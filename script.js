// Update these links with your real contact details before publishing
const PROFILE_CONFIG = {
  email: "ogsammie07@gmail.com",
  linkedinUrl: "",
  githubUrl: "",
  tableauUrl: ""
};

const SQL_SNIPPETS = {
  greenharvest: {
    title: "GreenHarvest Agritech — Cleaning Views & Data Audit",
    subtitle: "Excerpt from greenharvest_queries.sql (MySQL 8 / SQLite)",
    code: `-- 0a. Base view: remove exact duplicates, standardize text, cast numeric fields
CREATE VIEW v_harvest_base AS
SELECT DISTINCT
    h.HarvestID,
    h.FarmID,
    f.Zone,
    f.FarmName,
    f.SizeHectares AS FarmSizeHa,
    UPPER(TRIM(h.Crop)) AS Crop,
    h.PlotAreaHectares AS PlotAreaHa,
    CASE WHEN h.YieldKg IS NULL OR TRIM(h.YieldKg) IN ('','unknown','n/a','N/A')
         THEN NULL ELSE CAST(h.YieldKg AS DECIMAL(14,2)) END AS YieldKg,
    h.SpoilageKg,
    CASE WHEN UPPER(TRIM(h.ColdChainUsed)) IN ('YES','Y') THEN 'Yes'
         WHEN UPPER(TRIM(h.ColdChainUsed)) IN ('NO','N')  THEN 'No'
         ELSE 'Unknown' END AS ColdChain,
    CASE WHEN h.PricePerKg IS NULL OR TRIM(h.PricePerKg) IN ('','unknown','n/a','N/A')
         THEN NULL ELSE CAST(h.PricePerKg AS DECIMAL(10,2)) END AS PricePerKg
FROM harvests h
JOIN farms f ON f.FarmID = h.FarmID;

-- 5. Value of spoilage by crop and zone (cold-chain gap)
SELECT Crop, Zone,
       COUNT(*) AS harvests_with_price,
       ROUND(SUM(SpoilageKg), 0) AS spoilage_kg,
       ROUND(SUM(SpoilageKg * PricePerKg), 0) AS loss_value,
       ROUND(SUM(CASE WHEN ColdChain <> 'Yes' THEN SpoilageKg * PricePerKg ELSE 0 END), 0)
           AS loss_value_without_cold_chain
FROM v_harvest_clean
WHERE spoilage_valid = 1 AND PricePerKg IS NOT NULL
GROUP BY Crop, Zone
ORDER BY loss_value DESC;

-- 6. Flag farms where >= 25% of records contain impossible values
WITH flagged AS (
    SELECT b.FarmID, b.FarmName, b.Zone,
           CASE WHEN b.YieldKg <= 0
                  OR (b.YieldKg > 0 AND b.YieldKg / b.PlotAreaHa > 3 * k.AvgYieldPerHa)
                  OR (b.YieldKg > 0 AND (b.SpoilageKg > b.YieldKg OR b.SpoilageKg / b.YieldKg > 0.5))
                  OR b.PlotAreaHa > b.FarmSizeHa
                THEN 1 ELSE 0 END AS impossible
    FROM v_harvest_base b
    LEFT JOIN v_crop_benchmark k ON k.Crop = b.Crop
)
SELECT FarmID, FarmName, Zone,
       COUNT(*) AS records,
       SUM(impossible) AS impossible_records,
       ROUND(100.0 * SUM(impossible) / COUNT(*), 1) AS pct_impossible,
       CASE WHEN SUM(impossible) >= 0.25 * COUNT(*) THEN 'EXCLUDE' ELSE 'KEEP' END AS decision
FROM flagged
GROUP BY FarmID, FarmName, Zone
ORDER BY pct_impossible DESC;`
  },
  lagosmart: {
    title: "Lagos Mart — Retail Operations SQL",
    subtitle: "Schema & management queries from student_exercise_lagos_mart.sql",
    code: `-- Relational schema: customers -> orders <- products
CREATE TABLE customers (
    customer_id   INT PRIMARY KEY,
    customer_name VARCHAR(50) NOT NULL,
    gender        CHAR(1),
    city          VARCHAR(50),
    signup_date   DATE
);

CREATE TABLE products (
    product_id   INT PRIMARY KEY,
    product_name VARCHAR(50) NOT NULL,
    category     VARCHAR(50),
    unit_price   INT NOT NULL
);

CREATE TABLE orders (
    order_id    INT PRIMARY KEY,
    customer_id INT,
    product_id  INT,
    quantity    INT NOT NULL,
    order_date  DATE,
    status      VARCHAR(20), -- Delivered, Pending, Cancelled
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (product_id)  REFERENCES products(product_id)
);

-- Example: Lagos customers & high-value product lookup
SELECT customer_name, city
FROM customers
WHERE city = 'Lagos';

SELECT product_name, unit_price
FROM products
WHERE unit_price > 50000
ORDER BY unit_price DESC;`
  }
};

document.addEventListener("DOMContentLoaded", () => {
  const yearEl = document.getElementById("year");
  if (yearEl) yearEl.textContent = new Date().getFullYear();

  // Apply profile config
  const emailLink = document.getElementById("email-link");
  if (emailLink && PROFILE_CONFIG.email) {
    emailLink.textContent = PROFILE_CONFIG.email;
    emailLink.href = `mailto:${PROFILE_CONFIG.email}`;
  }

  const optionalLinks = [
    ["linkedin-link", PROFILE_CONFIG.linkedinUrl],
    ["github-link", PROFILE_CONFIG.githubUrl],
    ["tableau-link", PROFILE_CONFIG.tableauUrl]
  ];
  optionalLinks.forEach(([id, url]) => {
    const el = document.getElementById(id);
    if (!el) return;
    if (url) {
      el.href = url;
    } else {
      el.style.display = "none";
    }
  });

  // Copy email
  const copyEmailBtn = document.getElementById("copy-email-btn");
  if (copyEmailBtn) {
    copyEmailBtn.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(PROFILE_CONFIG.email);
        copyEmailBtn.textContent = "Copied";
        setTimeout(() => {
          copyEmailBtn.textContent = "Copy";
        }, 1800);
      } catch {
        copyEmailBtn.textContent = "Copy failed";
      }
    });
  }

  // Tool filter buttons
  const filterBtns = document.querySelectorAll(".filter-btn");
  const caseCards = document.querySelectorAll(".case-card");
  filterBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      filterBtns.forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");
      const filter = btn.dataset.filter;
      caseCards.forEach((card) => {
        const tools = (card.dataset.tools || "").split(" ");
        const show = filter === "all" || tools.includes(filter);
        card.classList.toggle("hidden-by-filter", !show);
      });
    });
  });

  // Multi-tab dashboard image switcher
  document.querySelectorAll(".case-visual").forEach((visual) => {
    const tabs = visual.querySelectorAll(".viewer-tab");
    const img = visual.querySelector(".dashboard-frame img");
    const caption = visual.querySelector(".dashboard-frame figcaption");
    tabs.forEach((tab) => {
      tab.addEventListener("click", () => {
        tabs.forEach((t) => t.classList.remove("active"));
        tab.classList.add("active");
        if (img && tab.dataset.img) {
          img.src = tab.dataset.img;
          img.alt = tab.dataset.caption || "Dashboard preview";
        }
        if (caption && tab.dataset.caption) {
          caption.textContent = `${tab.dataset.caption} (click image to enlarge)`;
        }
      });
    });
  });

  // Lightbox modal
  const lightbox = document.getElementById("lightbox");
  const lightboxImg = document.getElementById("lightbox-img");
  const lightboxCaption = document.getElementById("lightbox-caption");

  document.querySelectorAll(".zoomable-img").forEach((img) => {
    img.addEventListener("click", () => {
      if (!lightbox || !lightboxImg || !lightboxCaption) return;
      const figure = img.closest("figure");
      const figCaption = figure ? figure.querySelector("figcaption") : null;
      lightboxImg.src = img.src;
      lightboxImg.alt = img.alt;
      lightboxCaption.textContent = figCaption ? figCaption.textContent.replace(" (click image to enlarge)", "") : img.alt;
      lightbox.hidden = false;
      lightbox.setAttribute("aria-hidden", "false");
    });
  });

  // SQL modal
  const sqlModal = document.getElementById("sql-modal");
  const sqlTitle = document.getElementById("sql-modal-title");
  const sqlSubtitle = document.getElementById("sql-modal-subtitle");
  const sqlCode = document.getElementById("sql-modal-code");
  const copySqlBtn = document.getElementById("copy-sql-btn");

  document.querySelectorAll("[data-sql-modal]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const key = btn.dataset.sqlModal;
      const data = SQL_SNIPPETS[key];
      if (!data || !sqlModal) return;
      sqlTitle.textContent = data.title;
      sqlSubtitle.textContent = data.subtitle;
      sqlCode.textContent = data.code;
      sqlModal.hidden = false;
      sqlModal.setAttribute("aria-hidden", "false");
    });
  });

  if (copySqlBtn && sqlCode) {
    copySqlBtn.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(sqlCode.textContent);
        copySqlBtn.textContent = "Copied";
        setTimeout(() => {
          copySqlBtn.textContent = "Copy SQL";
        }, 1800);
      } catch {
        copySqlBtn.textContent = "Copy failed";
      }
    });
  }

  // Close modals
  const closeAllModals = () => {
    [lightbox, sqlModal].forEach((m) => {
      if (m) {
        m.hidden = true;
        m.setAttribute("aria-hidden", "true");
      }
    });
  };

  document.querySelectorAll("[data-close-modal]").forEach((el) => {
    el.addEventListener("click", closeAllModals);
  });

  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape") closeAllModals();
  });
});
