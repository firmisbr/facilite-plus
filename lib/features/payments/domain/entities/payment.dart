class Payment {
  const Payment({
    required this.id,
    required this.loanId,
    required this.amount,
    this.installmentNumber,
    this.paymentDate,
    this.method,
    this.lateFee,
    this.createdAt,
  });

  final String id;
  final String loanId;
  final String amount;
  final int? installmentNumber;
  final String? paymentDate;
  final String? method;
  final String? lateFee;
  final String? createdAt;

  Payment copyWith({
    String? amount,
    String? paymentDate,
    String? method,
    String? lateFee,
  }) {
    return Payment(
      id: id,
      loanId: loanId,
      amount: amount ?? this.amount,
      installmentNumber: installmentNumber,
      paymentDate: paymentDate ?? this.paymentDate,
      method: method ?? this.method,
      lateFee: lateFee ?? this.lateFee,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toSyncPayload() {
    return {
      'loan_id': loanId,
      'amount': amount,
      if (installmentNumber != null) 'installment_number': installmentNumber,
      if (paymentDate != null) 'payment_date': paymentDate,
      if (method != null) 'method': method,
      if (lateFee != null) 'late_fee': lateFee,
      if (createdAt != null) 'created_at': createdAt,
    };
  }
}
