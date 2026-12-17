alter table public.payments
  add column if not exists late_fee text;

comment on column public.payments.late_fee is
  'Juros de atraso cobrados nesta parcela, além do valor da parcela';
