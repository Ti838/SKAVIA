-- Six of the eight branches had no category, so their workers could not choose one.
-- Adds one category with four skills to each. Safe to run twice. Changes no existing row.

INSERT INTO public.categories (branch_id, name, slug, icon_name, description)
SELECT b.branch_id, v.name, v.slug, v.icon_name, v.description
FROM (VALUES
  ('BIZ', 'Office Setup & Maintenance', 'office-setup', 'business_center', 'Office furniture, repairs and regular upkeep'),
  ('AGRI', 'Irrigation & Farm Equipment', 'farm-irrigation', 'agriculture', 'Pumps, irrigation lines and farm machines'),
  ('LOGI', 'Moving & Loading', 'moving-loading', 'local_shipping', 'House and office moving, packing and loading'),
  ('DIGI', 'Phone & Computer Repair', 'phone-computer-repair', 'devices', 'Repair, setup and software help'),
  ('CONS', 'Masonry, Tiles & Waterproofing', 'masonry-tiles', 'construction', 'Brickwork, tiles, plaster and damp repair'),
  ('EVNT', 'Event Decoration, Sound & Lighting', 'event-setup', 'celebration', 'Stage, decoration, sound and lights for events')
) AS v(code, name, slug, icon_name, description)
JOIN public.branches b ON b.code = v.code
ON CONFLICT DO NOTHING;

INSERT INTO public.skills (category_id, name)
SELECT c.category_id, v.name
FROM (VALUES
  ('office-setup', 'Office Furniture Assembly'),
  ('office-setup', 'Partition & Glass Work'),
  ('office-setup', 'Office Cleaning'),
  ('office-setup', 'Regular Maintenance'),
  ('farm-irrigation', 'Water Pump Repair'),
  ('farm-irrigation', 'Drip & Sprinkler Irrigation'),
  ('farm-irrigation', 'Power Tiller & Tractor Repair'),
  ('farm-irrigation', 'Solar Pump Setup'),
  ('moving-loading', 'House Moving'),
  ('moving-loading', 'Office Moving'),
  ('moving-loading', 'Packing'),
  ('moving-loading', 'Loading & Unloading'),
  ('phone-computer-repair', 'Mobile Phone Repair'),
  ('phone-computer-repair', 'Laptop & Desktop Repair'),
  ('phone-computer-repair', 'Software Setup'),
  ('phone-computer-repair', 'Printer Setup & Repair'),
  ('masonry-tiles', 'Brick & Plaster Work'),
  ('masonry-tiles', 'Tile Fitting'),
  ('masonry-tiles', 'Roof Waterproofing'),
  ('masonry-tiles', 'Concrete Repair'),
  ('event-setup', 'Stage & Decoration'),
  ('event-setup', 'Sound System'),
  ('event-setup', 'Event Lighting'),
  ('event-setup', 'Generator Support')
) AS v(slug, name)
JOIN public.categories c ON c.slug = v.slug
WHERE NOT EXISTS (
  SELECT 1 FROM public.skills s WHERE s.category_id = c.category_id AND s.name = v.name
);
