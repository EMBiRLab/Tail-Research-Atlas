-- Retry failed author-list lookups, slowly, 15 per run.
-- Run it again until still_missing is 0.
set statement_timeout = '5min';

do $$
declare r record;
begin
  delete from paper_author_lists where authors is null;
  for r in
    select p.id from papers p
    where coalesce(p.doi, '') <> ''
      and not exists (select 1 from paper_author_lists l where l.paper_id = p.id)
    limit 15
  loop
    perform refresh_author_list(r.id);
    perform pg_sleep(1.5);
  end loop;
end $$;

select
  (select count(*) from paper_author_lists where authors is not null) as lists_saved,
  (select count(*) from papers p where coalesce(p.doi, '') <> ''
     and not exists (select 1 from paper_author_lists l
                     where l.paper_id = p.id and l.authors is not null)) as still_missing,
  (select count(*) from paper_author_lists l join papers p on p.id = l.paper_id
     where p.label like 'Libby%' and l.authors is not null) as libby_saved,
  (select status from extensions.http_get(
     'https://api.crossref.org/works/10.1038%2Fnature10710')) as crossref_status;
