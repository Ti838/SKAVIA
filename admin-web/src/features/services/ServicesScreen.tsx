'use client';

import { Plus, X } from 'lucide-react';
import { formatBdt } from '@/lib/formatters';
import { ListSearch } from '@/components/ui/ListSearch';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { useServices } from './use-services';

export default function ServicesScreen() {
  const {
    availableBranches,
    taxonomy,
    loading,
    error,
    modalOpen,
    setModalOpen,
    entryType,
    editingService,
    name,
    setName,
    description,
    setDescription,
    categoryId,
    setCategoryId,
    branchId,
    setBranchId,
    price,
    setPrice,
    pricePublic,
    setPricePublic,
    publishOnSave,
    setPublishOnSave,
    publicationConfirmed,
    setPublicationConfirmed,
    submitting,
    query,
    setQuery,
    listing,
    setListing,
    canManageServices,
    canToggleBranchCategory,
    loadTaxonomy,
    openCreate,
    openEdit,
    handleSubmit,
    handleToggleCategory,
    filtering,
    matchingServices,
    visibleCategories,
    publishedCount,
  } = useServices();

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <h1 className="font-heading text-3xl font-extrabold tracking-tight">Services</h1>
          <p className="mt-1 max-w-3xl text-sm" style={{ color: 'var(--text-secondary)' }}>
            Only reviewed listings appear in the customer catalog. Existing reference entries stay as drafts until their details and any public price are verified.
          </p>
        </div>
        {canManageServices && (
          <div className="flex flex-wrap gap-2">
            <button type="button" onClick={() => openCreate('service')} className="inline-flex items-center gap-2 rounded-lg px-3 py-2 text-sm font-semibold text-white" style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}>
              <Plus className="h-4 w-4" /> Add Service
            </button>
            <button type="button" onClick={() => openCreate('category')} className="rounded-lg border px-3 py-2 text-sm font-semibold" style={{ borderColor: 'var(--border-subtle)' }}>
              Add Category
            </button>
            <button type="button" onClick={() => openCreate('skill')} className="rounded-lg border px-3 py-2 text-sm font-semibold" style={{ borderColor: 'var(--border-subtle)' }}>
              Add Skill
            </button>
          </div>
        )}
      </div>

      {error && <ErrorPanel message={error} onRetry={() => void loadTaxonomy()} />}

      {taxonomy && taxonomy.services.length > 0 && (
        <div className="flex flex-wrap items-center gap-3">
          <ListSearch value={query} onChange={setQuery} label="Search services or categories" />
          <select
            aria-label="Listing status"
            value={listing}
            onChange={(e) => setListing(e.target.value as 'all' | 'published' | 'draft')}
            className="rounded-lg border px-3 py-2 text-sm"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          >
            <option value="all">All services</option>
            <option value="published">Published</option>
            <option value="draft">Drafts</option>
          </select>
          <p className="text-sm" style={{ color: 'var(--text-secondary)' }}>
            {publishedCount} of {taxonomy.services.length} published
          </p>
        </div>
      )}

      {loading || !taxonomy ? (
        <LoadingPanel />
      ) : taxonomy.categories.length === 0 ? (
        <div className="rounded-2xl border p-8 text-center text-sm" style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-surface)', color: 'var(--text-secondary)' }}>
          No categories are available for this admin scope.
        </div>
      ) : (
        <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
          {visibleCategories.length === 0 && (
            <p className="text-sm" style={{ color: 'var(--text-secondary)' }}>
              No services match this search and status.
            </p>
          )}
          {visibleCategories.map((cat) => {
            const catServices = matchingServices.filter((service) => service.category_id === cat.category_id);
            const catSkills = taxonomy.skills.filter((skill) => skill.category_id === cat.category_id);
            return (
              <section key={cat.category_id} className="space-y-4 rounded-2xl border p-5" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
                <div className="flex items-center justify-between gap-3">
                  <div>
                    <h2 className="text-base font-semibold">{cat.name}</h2>
                    <p className="text-xs" style={{ color: 'var(--text-muted)' }}>{cat.branch_name || 'Global'} · {cat.slug}</p>
                  </div>
                  <div className="flex items-center gap-2">
                    <StatusBadge status={cat.is_active ? 'Active' : 'Suspended'} />
                    {canToggleBranchCategory && (
                      <button type="button" disabled={submitting} onClick={() => void handleToggleCategory(cat)} className="text-xs font-semibold text-blue-700 hover:underline disabled:opacity-50 dark:text-sky-400">
                        {cat.is_active ? 'Disable' : 'Enable'}
                      </button>
                    )}
                  </div>
                </div>

                <div className="space-y-2">
                  <p className="text-xs font-semibold uppercase" style={{ color: 'var(--text-muted)' }}>Services ({catServices.length})</p>
                  {catServices.length === 0 ? (
                    <p className="text-xs" style={{ color: 'var(--text-muted)' }}>{filtering ? 'No matching services here.' : 'No service records in this category.'}</p>
                  ) : (
                    <ul className="divide-y" style={{ borderColor: 'var(--border-subtle)' }}>
                      {catServices.map((service) => (
                        <li key={service.service_id} className="py-3">
                          <div className="flex flex-wrap items-start justify-between gap-3">
                            <div className="min-w-0 flex-1">
                              <div className="flex flex-wrap items-center gap-2">
                                <span className="text-sm font-semibold">{service.name}</span>
                                <StatusBadge status={service.is_published ? 'Published' : 'Draft'} />
                              </div>
                              {service.description && <p className="mt-1 line-clamp-2 text-xs" style={{ color: 'var(--text-secondary)' }}>{service.description}</p>}
                              <p className="mt-1 text-xs" style={{ color: 'var(--text-muted)' }}>
                                {service.is_published && service.is_price_public && service.base_price > 0
                                  ? `Public price: ${formatBdt(service.base_price)}`
                                  : service.is_published
                                    ? 'Public listing · quote required'
                                    : service.is_price_public && service.base_price > 0
                                      ? `Verified price held in draft: ${formatBdt(service.base_price)}`
                                      : 'Unverified reference price is hidden from customers'}
                              </p>
                            </div>
                            {canManageServices && <button type="button" onClick={() => openEdit(service)} className="rounded-lg border px-3 py-1.5 text-xs font-semibold" style={{ borderColor: 'var(--border-subtle)' }}>{service.is_published ? 'Edit listing' : 'Review / edit'}</button>}
                          </div>
                        </li>
                      ))}
                    </ul>
                  )}
                </div>

                <div className="flex flex-wrap gap-1.5 border-t pt-3" style={{ borderColor: 'var(--border-subtle)' }}>
                  {catSkills.length === 0 ? <span className="text-xs" style={{ color: 'var(--text-muted)' }}>No skills recorded.</span> : catSkills.map((skill) => <StatusBadge key={skill.skill_id} status={skill.name} variant="neutral" />)}
                </div>
              </section>
            );
          })}
        </div>
      )}

      {modalOpen && (
        <div className="fixed inset-0 z-[100] flex items-center justify-center bg-slate-950/55 p-4" onMouseDown={(event) => { if (event.target === event.currentTarget && !submitting) setModalOpen(false); }}>
          <section role="dialog" aria-modal="true" aria-labelledby="catalog-entry-title" className="max-h-[90vh] w-full max-w-2xl overflow-y-auto rounded-2xl border p-5 shadow-sm sm:p-7" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}>
            <div className="mb-5 flex items-start justify-between gap-3">
              <div>
                <h2 id="catalog-entry-title" className="text-xl font-bold">
                  {entryType === 'service' ? (editingService ? 'Review service listing' : 'Add service listing') : entryType === 'category' ? 'Add category' : 'Add skill tag'}
                </h2>
                <p className="mt-1 text-sm" style={{ color: 'var(--text-secondary)' }}>
                  {entryType === 'service' ? 'Save as a draft, then publish only after checking the service details.' : 'This entry is saved to the live catalog structure.'}
                </p>
              </div>
              <button type="button" aria-label="Close dialog" disabled={submitting} onClick={() => setModalOpen(false)} className="rounded-lg p-2 hover:bg-slate-100 disabled:opacity-50 dark:hover:bg-slate-800"><X className="h-5 w-5" /></button>
            </div>

            {error && <p role="alert" className="mb-4 rounded-lg border border-red-300 bg-red-50 px-3 py-2 text-sm text-red-800 dark:border-red-900 dark:bg-red-950/40 dark:text-red-200">{error}</p>}

            <form onSubmit={(event) => void handleSubmit(event)} className="space-y-4">
              {entryType === 'service' ? (
                <>
                  {!editingService && (
                    <label className="block space-y-1.5 text-sm font-medium">
                      <span>Category</span>
                      <select required value={categoryId} onChange={(event) => setCategoryId(event.target.value)} className="w-full rounded-lg border px-3 py-2.5" style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}>
                        <option value="">Choose a category</option>
                        {taxonomy?.categories.filter((item) => item.is_active).map((item) => <option key={item.category_id} value={item.category_id}>{item.name}</option>)}
                      </select>
                    </label>
                  )}
                  <label className="block space-y-1.5 text-sm font-medium">
                    <span>Service name</span>
                    <input required minLength={2} maxLength={150} value={name} onChange={(event) => setName(event.target.value)} className="w-full rounded-lg border px-3 py-2.5" style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }} />
                  </label>
                  <label className="block space-y-1.5 text-sm font-medium">
                    <span>Accurate service description</span>
                    <textarea required={publishOnSave} maxLength={2000} rows={4} value={description} onChange={(event) => setDescription(event.target.value)} placeholder="Describe the actual work included and any limits. Avoid guarantees that are not offered." className="w-full resize-y rounded-lg border px-3 py-2.5" style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }} />
                  </label>
                  <label className="block space-y-1.5 text-sm font-medium">
                    <span>Verified public price (BDT)</span>
                    <input type="number" min="1" step="0.01" value={price} onChange={(event) => setPrice(event.target.value)} disabled={!pricePublic} placeholder="Leave empty until confirmed" className="w-full rounded-lg border px-3 py-2.5 tabular-nums disabled:opacity-60" style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }} />
                    <span className="block text-xs font-normal" style={{ color: 'var(--text-muted)' }}>Draft reference prices stay hidden. A price is shown only when you verify it and turn on public pricing.</span>
                  </label>
                  <label className="flex items-start gap-3 rounded-lg border p-3 text-sm" style={{ borderColor: 'var(--border-subtle)' }}>
                    <input type="checkbox" checked={pricePublic} onChange={(event) => setPricePublic(event.target.checked)} className="mt-1" />
                    <span><strong>Show this verified price publicly</strong><span className="mt-0.5 block text-xs font-normal" style={{ color: 'var(--text-muted)' }}>Changing or approving a public price may require a fresh admin verification step.</span></span>
                  </label>
                  <label className="flex items-start gap-3 rounded-lg border p-3 text-sm" style={{ borderColor: 'var(--border-subtle)' }}>
                    <input type="checkbox" checked={publishOnSave} onChange={(event) => { setPublishOnSave(event.target.checked); setPublicationConfirmed(false); }} className="mt-1" />
                    <span><strong>Publish this listing</strong><span className="mt-0.5 block text-xs font-normal" style={{ color: 'var(--text-muted)' }}>Published entries become visible on the website and in supported app versions.</span></span>
                  </label>
                  {publishOnSave && (!editingService || !editingService.is_published) && (
                    <label className="flex items-start gap-3 rounded-lg border p-3 text-sm" style={{ borderColor: 'var(--border-subtle)' }}>
                      <input type="checkbox" required checked={publicationConfirmed} onChange={(event) => setPublicationConfirmed(event.target.checked)} className="mt-1" />
                      <span>I reviewed the name, description, availability, and any public price; they are accurate for SKAVIA.</span>
                    </label>
                  )}
                </>
              ) : entryType === 'category' ? (
                <>
                  <label className="block space-y-1.5 text-sm font-medium"><span>Branch</span><select value={branchId} onChange={(event) => setBranchId(event.target.value)} className="w-full rounded-lg border px-3 py-2.5" style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}><option value="">Global / shared</option>{availableBranches.map((branch) => <option key={branch.branch_id} value={branch.branch_id}>{branch.name} ({branch.code})</option>)}</select></label>
                  <label className="block space-y-1.5 text-sm font-medium"><span>Category name</span><input required minLength={2} maxLength={100} value={name} onChange={(event) => setName(event.target.value)} className="w-full rounded-lg border px-3 py-2.5" style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }} /></label>
                </>
              ) : (
                <>
                  <label className="block space-y-1.5 text-sm font-medium"><span>Category</span><select required value={categoryId} onChange={(event) => setCategoryId(event.target.value)} className="w-full rounded-lg border px-3 py-2.5" style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}><option value="">Choose a category</option>{taxonomy?.categories.filter((item) => item.is_active).map((item) => <option key={item.category_id} value={item.category_id}>{item.name}</option>)}</select></label>
                  <label className="block space-y-1.5 text-sm font-medium"><span>Skill tag</span><input required minLength={2} maxLength={100} value={name} onChange={(event) => setName(event.target.value)} className="w-full rounded-lg border px-3 py-2.5" style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }} /></label>
                </>
              )}
              <div className="flex justify-end gap-2 border-t pt-4" style={{ borderColor: 'var(--border-subtle)' }}>
                <button type="button" disabled={submitting} onClick={() => setModalOpen(false)} className="rounded-lg border px-4 py-2 text-sm font-semibold disabled:opacity-50" style={{ borderColor: 'var(--border-subtle)' }}>Cancel</button>
                <button type="submit" disabled={submitting} className="rounded-lg px-4 py-2 text-sm font-semibold text-white disabled:opacity-50" style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}>{submitting ? 'Saving…' : entryType === 'service' ? (publishOnSave ? 'Save & publish' : 'Save draft') : 'Save entry'}</button>
              </div>
            </form>
          </section>
        </div>
      )}
    </div>
  );
}
