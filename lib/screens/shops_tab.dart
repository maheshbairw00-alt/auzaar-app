import 'package:flutter/material.dart';

import '../widgets/common.dart';

/// दुकानें: अभी जगह रखी है, दुकानों की सुविधा बाद में जुड़ेगी
class ShopsTab extends StatelessWidget {
  const ShopsTab({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('दुकानें')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(color: kSoft, shape: BoxShape.circle),
                child: const Icon(Icons.storefront_outlined, size: 48, color: kGreen),
              ),
              const SizedBox(height: 18),
              const Text('दुकानें जल्द आ रही हैं',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kDark)),
              const SizedBox(height: 8),
              const Text('अपने गाँव की दुकानें देखें, सामान चुनें और पर्ची भेजकर मँगवाएँ।',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Colors.black54, height: 1.5)),
            ]),
          ),
        ),
      );
}
