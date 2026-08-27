/// 신고 사유. 저장값(wire)은 public.reports.reason 의 CHECK 제약과 맞춘다.
enum ReportReason {
  spam('spam', '스팸 · 광고'),
  harassment('harassment', '괴롭힘 · 욕설'),
  inappropriate('inappropriate', '부적절한 내용'),
  impersonation('impersonation', '사칭'),
  other('other', '기타');

  const ReportReason(this.wire, this.label);

  final String wire;
  final String label;
}
