# SKAVIA Financial & Bootstrap Entity Relationships

```mermaid
erDiagram
    CHART_OF_ACCOUNTS ||--o{ JOURNAL_LINES : classifies
    JOURNAL_ENTRIES ||--|{ JOURNAL_LINES : balances
    BRANCHES ||--o{ JOURNAL_ENTRIES : scopes
    BRANCHES ||--o{ EXPENSES : incurs
    EXPENSES ||--o| JOURNAL_ENTRIES : posts
    EXPENSES ||--o| FINANCIAL_DOCUMENTS : issues
    PAYMENTS ||--o{ FINANCIAL_DOCUMENTS : generates
    FINANCIAL_DOCUMENTS ||--o{ FINANCIAL_DOCUMENT_LINE_ITEMS : itemizes
    FINANCIAL_DOCUMENTS ||--o{ FINANCIAL_DOCUMENT_EVENTS : audits
    RECONCILIATION_RUNS ||--o{ RECONCILIATION_ITEMS : tracks
    USERS ||--o| SYSTEM_BOOTSTRAP_STATE : initializes
```
