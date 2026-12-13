# 03 — Financial Receipt, Invoice & Document Generation Specification

Implemented across PostgreSQL (`document_sequences`, `financial_documents`, `financial_document_line_items`, `financial_document_events`), Server Engines (`pdf-receipt.ts`, `financial-ecosystem-service.ts`, `pricing-calculator.ts`), Email Attachments (`email.ts`), Public QR Verification (`/verify/[token]`), Admin Web (`FinancialEcosystemPanel`), and Flutter Mobile (`InvoiceScreen`, `TransactionHistoryScreen`, `FinancialDocumentsRemoteDataSource`).

- **Formats:** Server-generated pure-TypeScript PDF 1.4 (`A4 [595x842]` & `80mm Thermal [226x640]`) with native vector QR matrix + pure-Dart offline fallback PDF (`PdfInvoiceGenerator`).
- **Tax Disclosure:** `tax_configurations` enforces `BD-VAT-UNCONFIGURED` (0.00%, unregistered) until a valid BIN registration is configured.
