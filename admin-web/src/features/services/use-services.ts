'use client';

import { useCallback, useEffect, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { ServiceTaxonomyDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { matchesSearch } from '@/components/ui/ListSearch';

type EntryType = 'service' | 'category' | 'skill';

type CatalogService = ServiceTaxonomyDto['services'][number];

/** What ServicesScreen knows and does; the screen itself only lays it out. */
export function useServices() {
  const { session, availableBranches, selectedBranchId, openStepUp } = useAdminSession();

  const [taxonomy, setTaxonomy] = useState<ServiceTaxonomyDto | null>(null);

  const [loading, setLoading] = useState(true);

  const [error, setError] = useState<string | null>(null);

  const [modalOpen, setModalOpen] = useState(false);

  const [entryType, setEntryType] = useState<EntryType>('service');

  const [editingService, setEditingService] = useState<CatalogService | null>(null);

  const [name, setName] = useState('');

  const [description, setDescription] = useState('');

  const [categoryId, setCategoryId] = useState('');

  const [branchId, setBranchId] = useState('');

  const [price, setPrice] = useState('');

  const [pricePublic, setPricePublic] = useState(false);

  const [publishOnSave, setPublishOnSave] = useState(false);

  const [publicationConfirmed, setPublicationConfirmed] = useState(false);

  const [submitting, setSubmitting] = useState(false);

  const [query, setQuery] = useState('');

  const [listing, setListing] = useState<'all' | 'published' | 'draft'>('all');

  const canManageServices = session.effectivePermissions.includes('service.manage');

  const canToggleBranchCategory =
    canManageServices || session.effectivePermissions.includes('service.branch.manage');

  const loadTaxonomy = useCallback(async (silent = false) => {
    if (!silent) setLoading(true);
    setError(null);
    try {
      const qs = selectedBranchId ? `?branchId=${encodeURIComponent(selectedBranchId)}` : '';
      const res = await apiFetch<{ taxonomy: ServiceTaxonomyDto }>(`/api/admin/services${qs}`);
      setTaxonomy(res.taxonomy);
      setCategoryId((prev) => prev || res.taxonomy.categories.find((item) => item.is_active)?.category_id || '');
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading service catalog.');
    } finally {
      if (!silent) setLoading(false);
    }
  }, [selectedBranchId]);

  useEffect(() => {
    void loadTaxonomy();
  }, [loadTaxonomy]);

  useEffect(() => {
    if (!modalOpen) return;
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape' && !submitting) setModalOpen(false);
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [modalOpen, submitting]);

  function openCreate(type: EntryType) {
    setEntryType(type);
    setEditingService(null);
    setName('');
    setDescription('');
    setCategoryId(taxonomy?.categories.find((item) => item.is_active)?.category_id ?? '');
    setBranchId(selectedBranchId ?? '');
    setPrice('');
    setPricePublic(false);
    setPublishOnSave(false);
    setPublicationConfirmed(false);
    setError(null);
    setModalOpen(true);
  }

  function openEdit(service: CatalogService) {
    setEntryType('service');
    setEditingService(service);
    setName(service.name);
    setDescription(service.description ?? '');
    setCategoryId(service.category_id);
    setPrice(service.is_price_public && service.base_price > 0 ? String(service.base_price) : '');
    setPricePublic(service.is_price_public);
    setPublishOnSave(service.is_published);
    setPublicationConfirmed(false);
    setError(null);
    setModalOpen(true);
  }

  async function refreshAfterMutation() {
    await loadTaxonomy(true);
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!taxonomy) return;
    setSubmitting(true);
    setError(null);
    try {
      if (entryType === 'service') {
        const cleanName = name.trim();
        const cleanDescription = description.trim();
        const priceNumber = price.trim() ? Number(price) : undefined;
        if (pricePublic && (!priceNumber || !Number.isFinite(priceNumber) || priceNumber <= 0)) {
          setError('Enter the verified public price, or turn off public pricing.');
          return;
        }
        if (publishOnSave && cleanDescription.length < 20) {
          setError('Add an accurate service description with at least 20 characters before publishing.');
          return;
        }
        if (publishOnSave && !publicationConfirmed && (!editingService || !editingService.is_published)) {
          setError('Confirm that the service name, description, availability, and public price are accurate.');
          return;
        }

        if (editingService) {
          await apiFetch('/api/admin/services', {
            method: 'POST',
            body: JSON.stringify({
              type: 'service',
              action: 'update',
              id: editingService.service_id,
              name: cleanName,
              description: cleanDescription,
              isPricePublic: pricePublic,
              ...(pricePublic && priceNumber !== undefined ? { basePrice: priceNumber } : {}),
            }),
          });
          if (publishOnSave !== editingService.is_published) {
            await apiFetch('/api/admin/services', {
              method: 'POST',
              body: JSON.stringify({
                type: 'service',
                action: 'toggle',
                id: editingService.service_id,
                isPublished: publishOnSave,
                publicationConfirmed: publicationConfirmed || editingService.is_published,
                description: cleanDescription,
                basePrice: pricePublic ? priceNumber : undefined,
                isPricePublic: pricePublic,
              }),
            });
          }
        } else {
          if (!categoryId) {
            setError('Choose an active category for this service.');
            return;
          }
          await apiFetch('/api/admin/services', {
            method: 'POST',
            body: JSON.stringify({
              type: 'service',
              action: 'create',
              categoryId,
              name: cleanName,
              description: cleanDescription,
              ...(pricePublic && priceNumber !== undefined ? { basePrice: priceNumber } : {}),
              isPricePublic: pricePublic,
              isPublished: publishOnSave,
              publicationConfirmed,
            }),
          });
        }
      } else if (entryType === 'category') {
        const cleanName = name.trim();
        const slug = cleanName.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
        await apiFetch('/api/admin/services', {
          method: 'POST',
          body: JSON.stringify({
            type: 'category',
            action: 'create',
            name: cleanName,
            slug: slug || `category-${Date.now()}`,
            branchId: branchId || undefined,
          }),
        });
      } else {
        if (!categoryId) {
          setError('Choose an active category for this skill.');
          return;
        }
        await apiFetch('/api/admin/services', {
          method: 'POST',
          body: JSON.stringify({
            type: 'skill',
            action: 'create',
            categoryId,
            name: name.trim(),
          }),
        });
      }

      setModalOpen(false);
      await refreshAfterMutation();
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') openStepUp();
      setError(err instanceof AdminApiError ? err.message : 'Failed saving the catalog entry.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleToggleCategory(cat: ServiceTaxonomyDto['categories'][number]) {
    setSubmitting(true);
    setError(null);
    try {
      await apiFetch('/api/admin/services', {
        method: 'POST',
        body: JSON.stringify({
          type: 'category',
          action: 'toggle',
          id: cat.category_id,
          branchId: cat.branch_id ?? undefined,
          isActive: !cat.is_active,
        }),
      });
      await refreshAfterMutation();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed updating the category.');
    } finally {
      setSubmitting(false);
    }
  }

  const filtering = query.trim() !== '' || listing !== 'all';

  const matchingServices = (taxonomy?.services ?? []).filter(
    (service) =>
      (listing === 'all' || service.is_published === (listing === 'published')) &&
      matchesSearch(
        query,
        service.name,
        service.description,
        taxonomy?.categories.find((cat) => cat.category_id === service.category_id)?.name
      )
  );

  const visibleCategories = (taxonomy?.categories ?? []).filter(
    (cat) =>
      !filtering ||
      matchingServices.some((service) => service.category_id === cat.category_id) ||
      (listing === 'all' && matchesSearch(query, cat.name))
  );

  const publishedCount = (taxonomy?.services ?? []).filter((service) => service.is_published).length;

  return {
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
  };
}
